// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// See dragdetector.h.

#include "dragdetector.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QStyleHints>

KeelDragDetector::KeelDragDetector(QQuickItem *parent)
    : QQuickItem(parent)
{
    setAcceptedMouseButtons(Qt::LeftButton);
    setFiltersChildMouseEvents(true);
}

void KeelDragDetector::setFlickable(QQuickItem *flickable)
{
    if (flickable == m_flickable)
        return;
    m_flickable = flickable;
    emit flickableChanged();
}

void KeelDragDetector::reset()
{
    setHorizontalUnused(false);
    setVerticalUnused(false);
}

void KeelDragDetector::setHorizontalUnused(bool unused)
{
    if (unused == m_horizontalUnused)
        return;
    m_horizontalUnused = unused;
    emit horizontalDragUnusedChanged();
}

void KeelDragDetector::setVerticalUnused(bool unused)
{
    if (unused == m_verticalUnused)
        return;
    m_verticalUnused = unused;
    emit verticalDragUnusedChanged();
}

void KeelDragDetector::watch(QEvent *event)
{
    const QEvent::Type type = event->type();
    if (type == QEvent::MouseButtonRelease || type == QEvent::UngrabMouse) {
        reset();
        return;
    }
    if (type != QEvent::MouseButtonPress && type != QEvent::MouseMove)
        return;
    const QQuickItem *grabber = window() ? window()->mouseGrabberItem() : nullptr;
    if (!m_flickable || (grabber && grabber->keepMouseGrab()))
        return;

    // In this item's own axes: a landscape page is turned in the window.
    const QPoint pos = mapFromScene(static_cast<QMouseEvent *>(event)->scenePosition()).toPoint();
    if (type == QEvent::MouseButtonPress) {
        reset();
        m_press = pos;
        return;
    }
    const auto at = [this](const char *edge) { return m_flickable->property(edge).toBool(); };
    const QPoint d = pos - m_press;
    const int threshold = QGuiApplication::styleHints()->startDragDistance();
    if ((d.x() > threshold && at("atXBeginning")) || (d.x() < -threshold && at("atXEnd")))
        setHorizontalUnused(true);
    if (!m_flickable) // a handler of the change above may have deleted it
        return;
    if ((d.y() > threshold && at("atYBeginning")) || (d.y() < -threshold && at("atYEnd")))
        setVerticalUnused(true);
}

bool KeelDragDetector::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    Q_UNUSED(item)
    watch(event);
    return false;
}

void KeelDragDetector::mousePressEvent(QMouseEvent *event)
{
    watch(event);
}

void KeelDragDetector::mouseMoveEvent(QMouseEvent *event)
{
    watch(event);
}

void KeelDragDetector::mouseReleaseEvent(QMouseEvent *event)
{
    watch(event);
}

void KeelDragDetector::mouseUngrabEvent()
{
    reset();
}
