// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see quickscrollbuttonbase.h.

#include "quickscrollbuttonbase.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QStyleHints>
#include <QTouchEvent>

namespace {
constexpr int MousePoint = -2;
}

KeelQuickScrollButtonBase::KeelQuickScrollButtonBase(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
    setAcceptedMouseButtons(Qt::LeftButton);
    connect(this, &QQuickItem::enabledChanged, this, &KeelQuickScrollButtonBase::watchWindow);
}

void KeelQuickScrollButtonBase::setFlickable(QQuickItem *flickable)
{
    if (flickable == m_flickable)
        return;
    if (m_flickable)
        disconnect(m_flickable, &QQuickItem::windowChanged, this, nullptr);
    m_flickable = flickable;
    if (m_flickable)
        connect(m_flickable, &QQuickItem::windowChanged, this, &KeelQuickScrollButtonBase::watchWindow);
    watchWindow();
    emit flickableChanged();
}

void KeelQuickScrollButtonBase::watchWindow()
{
    QQuickWindow *window = isEnabled() && m_flickable ? m_flickable->window() : nullptr;
    if (window == m_window)
        return;
    if (m_window)
        m_window->removeEventFilter(this);
    m_window = window;
    if (m_window)
        m_window->installEventFilter(this);
    m_point = -1;
    setPressed(false);
}

void KeelQuickScrollButtonBase::setPressed(bool pressed)
{
    if (pressed == m_pressed)
        return;
    m_pressed = pressed;
    emit pressedChanged();
}

void KeelQuickScrollButtonBase::press(const QPointF &windowPos, int point)
{
    if (m_point != -1 || !m_flickable || !contains(mapFromScene(windowPos)))
        return;
    m_point = point;
    m_pressPos = windowPos;
    setPressed(true);
}

void KeelQuickScrollButtonBase::move(const QPointF &windowPos)
{
    if (qAbs(windowPos.y() - m_pressPos.y()) > QGuiApplication::styleHints()->startDragDistance())
        setPressed(false);
}

// In the list, or in something beside it with the list as its `flickable`, as
// the Scrollbar: its letter stands on the arrows in the middle of a list.
bool KeelQuickScrollButtonBase::belongsToList(QQuickItem *item) const
{
    for (; item; item = item->parentItem()) {
        if (item == m_flickable || item->property("flickable").value<QQuickItem *>() == m_flickable)
            return true;
    }
    return false;
}

void KeelQuickScrollButtonBase::release(QPointerEvent *event, const QEventPoint &point)
{
    m_point = -1;
    auto *holder = qobject_cast<QQuickItem *>(event->exclusiveGrabber(point));
    if (m_pressed && m_flickable && belongsToList(holder)
        && contains(mapFromScene(point.position()))) {
        emit clicked();
        event->setExclusiveGrabber(point, this);
    }
    setPressed(false);
}

// The window's events, before Qt Quick has them: position() is the place in the
// window, and scenePosition() is still the one on the screen for a touch.
bool KeelQuickScrollButtonBase::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_window)
        return KeelSilicaControl::eventFilter(watched, event);
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonDblClick:
        press(static_cast<QMouseEvent *>(event)->position(), MousePoint);
        break;
    case QEvent::MouseMove:
        if (m_point == MousePoint)
            move(static_cast<QMouseEvent *>(event)->position());
        break;
    case QEvent::MouseButtonRelease:
        if (m_point == MousePoint) {
            auto *mouse = static_cast<QMouseEvent *>(event);
            release(mouse, mouse->points().first());
        }
        break;
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
        for (const QEventPoint &point : static_cast<QTouchEvent *>(event)->points()) {
            if (point.state() == QEventPoint::Pressed)
                press(point.position(), point.id());
            else if (point.id() != m_point)
                continue;
            else if (point.state() == QEventPoint::Released)
                release(static_cast<QPointerEvent *>(event), point);
            else
                move(point.position());
        }
        break;
    case QEvent::TouchCancel:
        m_point = -1;
        setPressed(false);
        break;
    default:
        break;
    }
    return false;
}

// At rest the press is the button's, not the row's under it.
void KeelQuickScrollButtonBase::mousePressEvent(QMouseEvent *event)
{
    event->accept();
}
