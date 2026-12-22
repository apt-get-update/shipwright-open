// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see touchblocker.h.

#include "touchblocker.h"

#include <QEvent>
#include <QMouseEvent>
#include <QTouchEvent>

KeelTouchBlocker::KeelTouchBlocker(QQuickItem *parent)
    : QQuickItem(parent)
{
    setAcceptedMouseButtons(Qt::AllButtons);
    // Qt 6 gives an item touch events only when it asks for them (Qt 5
    // gave them to every item), so that touchEvent() below is called.
    setAcceptTouchEvents(true);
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
    if (!m_target || watched != m_target)
        return QQuickItem::eventFilter(watched, event);
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonRelease:
    case QEvent::MouseMove:
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
        return true;
    default:
        return QQuickItem::eventFilter(watched, event);
    }
}

void KeelTouchBlocker::mousePressEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::mouseMoveEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::mouseReleaseEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::mouseDoubleClickEvent(QMouseEvent *event)
{
    event->accept();
}

void KeelTouchBlocker::touchEvent(QTouchEvent *event)
{
    event->accept();
}
