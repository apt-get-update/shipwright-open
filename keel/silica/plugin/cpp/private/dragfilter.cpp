// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see dragfilter.h.

#include "dragfilter.h"
#include "windowitem.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QStyleHints>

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
    // The nearest window item above (the ApplicationWindow's); none: nothing.
    m_windowItem = KeelWindowItem::of(m_item);
    if (!m_windowItem)
        return;
    m_start = m_item->mapToScene(QPointF(x, y));
    m_active = true;
    m_windowItem->addChildMouseFilter(this);
    if (atEdge(m_start))
        setCanceled(true);
}

void KeelDragFilterAttached::end()
{
    if (m_windowItem)
        m_windowItem->removeChildMouseFilter(this);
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

void KeelDragFilterAttached::release(QQuickItem *watched, const QPointF &scenePos)
{
    if (atEdge(scenePos))
        setCanceled(true);
    // The item lets go of the mouse before the release reaches it: its
    // press ends as canceled, with no click.
    if (m_canceled && watched && watched->window() && watched->window()->mouseGrabberItem() == watched)
        watched->ungrabMouse();
    end();
}

// From the window item's child mouse filter: mouse press, release, move
// and ungrab of the items under it. Never consumes.
bool KeelDragFilterAttached::eventFilter(QObject *watched, QEvent *event)
{
    auto *item = qobject_cast<QQuickItem *>(watched);
    if (!item)
        return false;
    switch (event->type()) {
    case QEvent::MouseMove:
        move(static_cast<QMouseEvent *>(event)->scenePosition());
        break;
    case QEvent::MouseButtonRelease:
        release(item, static_cast<QMouseEvent *>(event)->scenePosition());
        break;
    default:
        break;
    }
    return false;
}
