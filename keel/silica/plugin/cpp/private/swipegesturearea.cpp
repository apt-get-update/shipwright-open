// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see swipegesturearea.h.

#include "swipegesturearea.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QStyleHints>
#include <QTouchEvent>
#include <QtMath>

KeelSwipeGestureArea::KeelSwipeGestureArea(QQuickItem *parent)
    : QQuickItem(parent)
    , m_thresholdX(QGuiApplication::styleHints()->startDragDistance())
    , m_thresholdY(QGuiApplication::styleHints()->startDragDistance())
{
    setFiltersChildMouseEvents(true);
    setAcceptedMouseButtons(Qt::LeftButton);
}

void KeelSwipeGestureArea::setSwipeEnabled(bool enabled)
{
    m_swipeEnabled = enabled;
    emit swipeEnabledChanged();
    if (m_pressed && !m_swipeEnabled)
        endGesture();
}

void KeelSwipeGestureArea::setThresholdX(int threshold)
{
    if (threshold == m_thresholdX)
        return;
    m_thresholdX = threshold;
    emit thresholdXChanged();
}

void KeelSwipeGestureArea::setThresholdY(int threshold)
{
    if (threshold == m_thresholdY)
        return;
    m_thresholdY = threshold;
    emit thresholdYChanged();
}

void KeelSwipeGestureArea::setAllowedDirections(Directions directions)
{
    m_allowed = directions;
    if (m_inProgress && !(m_allowed & m_direction))
        endGesture();
    emit allowedDirectionsChanged();
}

void KeelSwipeGestureArea::setForceDirections(Directions directions)
{
    m_force = directions;
    if (m_inProgress && grabberIsOther() && !(m_force & m_direction))
        endGesture();
    emit forceDirectionsChanged();
}

void KeelSwipeGestureArea::endGesture()
{
    m_pressed = false;
    if (window() && window()->mouseGrabberItem() == this)
        ungrabMouse();
    m_captured = false;
    if (m_inProgress) {
        m_inProgress = false;
        emit gestureInProgressChanged();
    }
}

bool KeelSwipeGestureArea::grabberIsOther() const
{
    QQuickItem *grabber = window() ? window()->mouseGrabberItem() : nullptr;
    return grabber && grabber != this;
}

QPoint KeelSwipeGestureArea::localPoint(const QPointF &scenePos) const
{
    return mapFromScene(scenePos).toPoint();
}

void KeelSwipeGestureArea::press(const QPoint &pos)
{
    if (!m_swipeEnabled)
        return;
    m_origin = pos;
    m_pressed = true;
    m_captured = false;
}

void KeelSwipeGestureArea::move(const QPoint &pos)
{
    if (!m_pressed)
        return;
    const int dx = pos.x() - m_origin.x();
    const int dy = pos.y() - m_origin.y();

    if (!m_captured) {
        Direction captured;
        if (qAbs(dx) >= m_thresholdX)
            captured = dx > 0 ? DirectionRight : DirectionLeft;
        else if (qAbs(dy) >= m_thresholdY)
            captured = dy > 0 ? DirectionDown : DirectionUp;
        else
            return;

        m_direction = captured;
        m_origin = pos;
        m_captured = true;
        emit directionChanged();

        if (!(m_allowed & m_direction))
            return;  // captured, but not a gesture
        QQuickItem *grabber = window() ? window()->mouseGrabberItem() : nullptr;
        if (grabber && grabber != this) {
            if (!(m_force & m_direction)) {
                m_pressed = false;
                m_captured = false;
                return;
            }
            grabber->ungrabMouse();
            grabMouse();
        } else if (!grabber) {
            grabMouse();
        }
        m_swipeAmount = 0;
        emit swipeAmountChanged();
        m_inProgress = true;
        emit gestureInProgressChanged();
        return;
    }

    if (!m_inProgress)
        return;
    const bool horizontal = m_direction & DirectionHorizontal;
    m_swipeAmount = horizontal ? dx : dy;
    Direction flipped = m_direction;
    if (m_direction == DirectionLeft && dx > 0)
        flipped = DirectionRight;
    else if (m_direction == DirectionRight && dx < 0)
        flipped = DirectionLeft;
    else if (m_direction == DirectionUp && dy > 0)
        flipped = DirectionDown;
    else if (m_direction == DirectionDown && dy < 0)
        flipped = DirectionUp;
    if (flipped != m_direction) {
        m_direction = flipped;
        emit directionChanged();
    }
    emit swipeAmountChanged();
}

void KeelSwipeGestureArea::release()
{
    if (m_pressed)
        endGesture();
}

void KeelSwipeGestureArea::mousePressEvent(QMouseEvent *event)
{
    press(localPoint(event->scenePosition()));
    event->ignore();
}

void KeelSwipeGestureArea::mouseMoveEvent(QMouseEvent *event)
{
    move(localPoint(event->scenePosition()));
    event->ignore();
}

void KeelSwipeGestureArea::mouseReleaseEvent(QMouseEvent *event)
{
    release();
    event->ignore();
}

void KeelSwipeGestureArea::mouseUngrabEvent()
{
    // The grab went elsewhere (or the press ended) during a gesture.
    if (m_inProgress)
        endGesture();
}

void KeelSwipeGestureArea::touchEvent(QTouchEvent *event)
{
    if (event->type() == QEvent::TouchUpdate) {
        if (event->points().size() == 1)
            move(localPoint(event->points().first().scenePosition()));
        else if (event->points().size() > 1)
            endGesture();
    }
    event->ignore();
}

bool KeelSwipeGestureArea::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    Q_UNUSED(item)
    switch (event->type()) {
    case QEvent::MouseButtonPress:
        press(localPoint(static_cast<QMouseEvent *>(event)->scenePosition()));
        break;
    case QEvent::MouseMove:
        move(localPoint(static_cast<QMouseEvent *>(event)->scenePosition()));
        break;
    case QEvent::MouseButtonRelease:
        release();
        break;
    case QEvent::TouchUpdate: {
        auto *touch = static_cast<QTouchEvent *>(event);
        if (touch->points().size() == 1)
            move(localPoint(touch->points().first().scenePosition()));
        else if (touch->points().size() > 1)
            endGesture();
        break;
    }
    default:
        break;
    }
    return false;
}
