// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// SwipeGestureArea (Sailfish.Silica.private 1.0): a reusable detector that
// reports a directional swipe, independent of the page stack. Clean-room
// behaviour, from the Silica behaviour spec:
// - Defaults: swipeEnabled, both thresholds = the start-drag distance,
//   direction Left, allowedDirections All, forceDirections None.
// - A press records the origin (rounded local position). The area's own
//   press stays accepted, so a bare area grabs at press and swipes itself;
//   swipeEnabled gates only the child filter.
// - A move past thresholdX (inclusive) captures horizontally; only below it,
//   a move past thresholdY captures vertically. Capture rebases the origin,
//   locks the axis and emits directionChanged.
// - A captured direction outside allowedDirections takes no grab and is not
//   in progress, but its moves keep updating swipeAmount and direction.
//   Otherwise the area takes the mouse grab; another item's
//   grab is stolen only for a direction in forceDirections, else the
//   gesture is dropped. Then swipeAmount = 0 and gestureInProgress = true.
// - While in progress, swipeAmount is the signed net displacement along the
//   locked axis (+ right / down) and direction follows its sign.
// - endGesture() ungrabs and clears gestureInProgress; swipeAmount and
//   direction keep their last values. Release and ungrab end the gesture.
// - The child filter never steals a child's event. A child's touch update
//   with more than one point ends the gesture; one point is left to the
//   synthesized mouse events.
// - Setters do nothing on an equal value.
// - Like Silica, reading thresholdY returns thresholdX (the setter and the
//   capture use the real Y threshold).
#ifndef KEEL_SWIPEGESTUREAREA_H
#define KEEL_SWIPEGESTUREAREA_H

#include <QPoint>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelSwipeGestureArea : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SwipeGestureArea)
    Q_PROPERTY(bool swipeEnabled READ swipeEnabled WRITE setSwipeEnabled NOTIFY swipeEnabledChanged)
    Q_PROPERTY(int thresholdX READ thresholdX WRITE setThresholdX NOTIFY thresholdXChanged)
    Q_PROPERTY(int thresholdY READ thresholdY WRITE setThresholdY NOTIFY thresholdYChanged)
    Q_PROPERTY(int swipeAmount READ swipeAmount NOTIFY swipeAmountChanged)
    Q_PROPERTY(bool gestureInProgress READ gestureInProgress NOTIFY gestureInProgressChanged)
    Q_PROPERTY(Direction direction READ direction NOTIFY directionChanged)
    Q_PROPERTY(Directions allowedDirections READ allowedDirections WRITE setAllowedDirections NOTIFY allowedDirectionsChanged)
    Q_PROPERTY(Directions forceDirections READ forceDirections WRITE setForceDirections NOTIFY forceDirectionsChanged)

public:
    enum Direction {
        DirectionNone = 0,
        DirectionLeft = 1,
        DirectionRight = 2,
        DirectionUp = 4,
        DirectionDown = 8,
        DirectionHorizontal = DirectionLeft | DirectionRight,
        DirectionVertical = DirectionUp | DirectionDown,
        DirectionAll = DirectionHorizontal | DirectionVertical
    };
    Q_ENUM(Direction)
    Q_DECLARE_FLAGS(Directions, Direction)
    Q_FLAG(Directions)

    explicit KeelSwipeGestureArea(QQuickItem *parent = nullptr);

    bool swipeEnabled() const { return m_swipeEnabled; }
    void setSwipeEnabled(bool enabled);
    int thresholdX() const { return m_thresholdX; }
    void setThresholdX(int threshold);
    // Silica's getter returns the X threshold; kept for 1:1 behaviour.
    int thresholdY() const { return m_thresholdX; }
    void setThresholdY(int threshold);
    int swipeAmount() const { return m_swipeAmount; }
    bool gestureInProgress() const { return m_inProgress; }
    Direction direction() const { return m_direction; }
    Directions allowedDirections() const { return m_allowed; }
    void setAllowedDirections(Directions directions);
    Directions forceDirections() const { return m_force; }
    void setForceDirections(Directions directions);

    Q_INVOKABLE void endGesture();

signals:
    void swipeEnabledChanged();
    void thresholdXChanged();
    void thresholdYChanged();
    void swipeAmountChanged();
    void gestureInProgressChanged();
    void directionChanged();
    void allowedDirectionsChanged();
    void forceDirectionsChanged();

protected:
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;

private:
    QPoint localPoint(const QPointF &scenePos) const;
    void press(const QPoint &pos);
    void move(const QPoint &pos);
    bool grabberIsOther() const;

    QPoint m_origin;
    int m_thresholdX;
    int m_thresholdY;
    int m_swipeAmount = 0;
    Direction m_direction = DirectionLeft;
    Directions m_allowed = DirectionAll;
    Directions m_force = DirectionNone;
    bool m_swipeEnabled = true;
    bool m_pressed = false;
    bool m_captured = false;
    bool m_inProgress = false;
};

Q_DECLARE_OPERATORS_FOR_FLAGS(KeelSwipeGestureArea::Directions)

#endif // KEEL_SWIPEGESTUREAREA_H
