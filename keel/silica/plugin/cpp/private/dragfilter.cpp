// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see dragfilter.h.

#include "dragfilter.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QStyleHints>
#include <QTouchEvent>

KeelDragFilterAttached::KeelDragFilterAttached(QObject *attachee)
    : QObject(attachee)
    , m_item(qobject_cast<QQuickItem *>(attachee))
{
}

void KeelDragFilterAttached::setScreenMargin(qreal margin)
{
    if (qFuzzyCompare(margin, m_screenMargin))
        return;
    m_screenMargin = margin;
    emit screenMarginChanged();
}

void KeelDragFilterAttached::setOrientations(int orientations)
{
    if (orientations == m_orientations)
        return;
    m_orientations = orientations;
    emit orientationsChanged();
}

void KeelDragFilterAttached::setCanceled(bool canceled)
{
    if (canceled == m_canceled)
        return;
    m_canceled = canceled;
    emit canceledChanged();
}

// The full-screen window item: the enclosing ApplicationWindow, else (a
// window that is not a Silica one, a test) the window's content item.
QQuickItem *KeelDragFilterAttached::findWindowItem() const
{
    for (QQuickItem *p = m_item ? m_item->parentItem() : nullptr; p; p = p->parentItem()) {
        if (p->metaObject()->indexOfProperty("__silica_applicationwindow_instance") >= 0)
            return p;
    }
    return m_item && m_item->window() ? m_item->window()->contentItem() : nullptr;
}

bool KeelDragFilterAttached::atEdge(const QPointF &scenePos) const
{
    if (!m_windowItem)
        return false;
    const QPointF p = m_windowItem->mapFromScene(scenePos);
    const qreal m = m_screenMargin;
    return p.x() < m || p.x() > m_windowItem->width() - m
           || p.y() < m || p.y() > m_windowItem->height() - m;
}

void KeelDragFilterAttached::begin(qreal x, qreal y)
{
    end();
    if (!m_item || !m_item->window())
        return;
    m_windowItem = findWindowItem();
    if (!m_windowItem)
        return;
    m_window = m_item->window();
    m_start = m_item->mapToScene(QPointF(x, y));
    m_active = true;
    m_window->installEventFilter(this);
    if (atEdge(m_start))
        setCanceled(true);
}

void KeelDragFilterAttached::end()
{
    if (m_window)
        m_window->removeEventFilter(this);
    m_window = nullptr;
    m_windowItem = nullptr;
    m_active = false;
    setCanceled(false);
}

void KeelDragFilterAttached::cancelClick()
{
    if (m_item && m_item->window() && m_item->window()->mouseGrabberItem() == m_item)
        m_item->ungrabMouse();
}

void KeelDragFilterAttached::move(const QPointF &scenePos)
{
    if (!m_active || m_canceled)
        return;
    const qreal threshold = 2 * QGuiApplication::styleHints()->startDragDistance();
    int orientations = m_orientations;
    if (orientations == Qt::Horizontal || orientations == Qt::Vertical) {
        // A single axis is the screen's: turned by 90 or 270 degrees, the
        // window's other one.
        const int angle = m_windowItem ? qRound(m_windowItem->property("screenRotation").toReal()) : 0;
        if (((angle % 360) + 360) % 360 == 90 || ((angle % 360) + 360) % 360 == 270)
            orientations ^= Qt::Horizontal | Qt::Vertical;
    }
    const QPointF d = scenePos - m_start;
    if (((orientations & Qt::Horizontal) && qAbs(d.x()) > threshold)
        || ((orientations & Qt::Vertical) && qAbs(d.y()) > threshold))
        setCanceled(true);
}

void KeelDragFilterAttached::release(QPointerEvent *event)
{
    if (!event->points().isEmpty() && atEdge(event->points().first().scenePosition()))
        setCanceled(true);
    if (m_canceled && m_item) {
        // The item lets go of the pointer before the release reaches it:
        // its press ends as canceled, with no click. This filter sees the
        // event before its delivery, so the grab is dropped on the event.
        for (const QEventPoint &point : event->points()) {
            if (event->exclusiveGrabber(point) == m_item)
                event->setExclusiveGrabber(point, nullptr);
        }
    }
    end();
}

bool KeelDragFilterAttached::eventFilter(QObject *watched, QEvent *event)
{
    Q_UNUSED(watched)
    switch (event->type()) {
    case QEvent::MouseMove:
        move(static_cast<QMouseEvent *>(event)->scenePosition());
        break;
    case QEvent::TouchUpdate: {
        auto *te = static_cast<QTouchEvent *>(event);
        if (!te->points().isEmpty())
            move(te->points().first().scenePosition());
        break;
    }
    case QEvent::MouseButtonRelease:
    case QEvent::TouchEnd:
        release(static_cast<QPointerEvent *>(event));
        break;
    case QEvent::TouchCancel:
        end();
        break;
    default:
        break;
    }
    return false;
}
