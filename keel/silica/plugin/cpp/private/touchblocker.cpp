// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see touchblocker.h.

#include "touchblocker.h"

#include <QEvent>
#include <QHoverEvent>
#include <QMouseEvent>
#include <QWheelEvent>

KeelTouchBlocker::KeelTouchBlocker(QQuickItem *parent)
    : QQuickItem(parent)
{
    setAcceptedMouseButtons(Qt::AllButtons);
    setAcceptHoverEvents(true);
}

KeelTouchBlocker::~KeelTouchBlocker()
{
    if (m_target)
        m_target->removeEventFilter(this);
}

void KeelTouchBlocker::setTarget(QQuickItem *target)
{
    if (target == m_target)
        return;
    if (m_target)
        m_target->removeEventFilter(this);
    m_target = target;
    if (m_target)
        m_target->installEventFilter(this);
    emit targetChanged();
}

bool KeelTouchBlocker::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_target || !isEnabled())
        return QQuickItem::eventFilter(watched, event);
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonRelease:
    case QEvent::MouseButtonDblClick:
    case QEvent::MouseMove:
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
    case QEvent::Wheel:
    case QEvent::HoverEnter:
    case QEvent::HoverMove:
        event->accept();
        return true;
    default:
        return QQuickItem::eventFilter(watched, event);
    }
}

void KeelTouchBlocker::mousePressEvent(QMouseEvent *event)
{
    setKeepMouseGrab(true);
    event->accept();
}

void KeelTouchBlocker::mouseMoveEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::mouseReleaseEvent(QMouseEvent *event)
{
    setKeepMouseGrab(false);
    event->accept();
}

void KeelTouchBlocker::mouseDoubleClickEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::wheelEvent(QWheelEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::hoverEnterEvent(QHoverEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::hoverMoveEvent(QHoverEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::hoverLeaveEvent(QHoverEvent *event)
{
    event->accept();
}
