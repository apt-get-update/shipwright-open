// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PulleyMenuLogic (Sailfish.Silica.private): the native half of Silica's BSD
// PulleyMenuBase.qml. API inferred from that file: `flickable`,
// `pullDownType`, `dragDistance`, monitorFlick(), outOfBounds(),
// finalPositionReached(), animateFlick(duration, position). BounceEffect
// (private/BoundsBehavior.qml): `flickable`, `active`, `difference`.
// Clean-room behaviour. The logic is a child of its menu (PulleyMenuBase)
// and reads the menu's _inactivePosition, _finalPosition and
// _activationPermitted:
//  - dragDistance: how far the flickable is past the menu's inactive
//    position towards the menu (0 when not);
//  - the menu becomes `active` when the user drags past the inactive
//    position with activation permitted at the start of the drag, and
//    inactive again when the flickable is back at the inactive position and
//    no longer moving;
//  - finalPositionReached() when a drag reaches the menu's final position;
//  - outOfBounds(), as in Silica: whether the pointer, carried on from where
//    it was let go at the flickable's velocity for the time since its last
//    move, ends within Theme.paddingMedium of (or past) the window edge on
//    the menu's far side;
//  - monitorFlick(), as in Silica: arms a watch on the flick that follows.
//    Once the flick is faster than the menu's _snapCalculationVelocity, the
//    first velocity change below it projects where the flick will come to
//    rest (contentY + v|v/deceleration|/2 - 7 px towards the motion); when
//    that is short of the inactive position by less than the menu's
//    _snapThreshold, animateFlick() takes the flickable there, in
//    sqrt(2 * distance / deceleration) seconds. flickEnded disarms it;
//  - a drag that may not open the menu (it began away from the inactive
//    position, or went from it into the content) sets the menu's
//    _activationInhibited until it is released: the menu's bounds behaviour
//    then stays put instead of flipping each frame at the content's end
//    (the page shook);
//  - as in Silica, a page that fits (contentHeight <= height) is held at
//    its bound while it moves or flicks and the menu is shut: under a
//    pull-down menu contentY stays at most the menu's _maxDragPosition,
//    under a push-up menu at least originY; not when the other end has a
//    menu that is enabled and visible;
//  - a flickable resting at a pull-down menu's inactive position stays
//    there when the position moves (a header that grows once loaded). As in
//    Silica, a push-up menu's rest never moves the view;
// BounceEffect, clean-room: `difference` is how far the pointer has been
// dragged on past the bound the view is at (atYBeginning/End,
// atXBeginning/End), less the start drag distance; `active` while it is
// positive. As in Silica, whatever the bounds behaviour: an axis bounces
// when the view flicks along it, or its content size is not the view's; on
// a view whose content fits, only towards a pulley menu that is there
// (pullDownMenu at the top, pushUpMenu at the bottom); sideways only when
// the content is wider than the view, and then the larger of the two
// overscrolls counts. Only a visible, enabled, interactive view bounces:
// one that stops being so cancels the bounce.
#ifndef KEEL_PULLEYMENULOGIC_H
#define KEEL_PULLEYMENULOGIC_H

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlListProperty>
#include <QtQml/qqmlregistration.h>

class KeelPulleyMenuLogic : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(PulleyMenuLogic)
    Q_PROPERTY(QQuickItem *flickable READ flickable WRITE setFlickable NOTIFY flickableChanged)
    Q_PROPERTY(bool pullDownType READ pullDownType WRITE setPullDownType NOTIFY pullDownTypeChanged)
    Q_PROPERTY(qreal dragDistance READ dragDistance NOTIFY dragDistanceChanged)

public:
    explicit KeelPulleyMenuLogic(QObject *parent = nullptr);
    ~KeelPulleyMenuLogic() override;

    QQuickItem *flickable() const { return m_flickable; }
    void setFlickable(QQuickItem *flickable);
    bool pullDownType() const { return m_pullDown; }
    void setPullDownType(bool pullDown);
    qreal dragDistance() const { return m_dragDistance; }

    Q_INVOKABLE void monitorFlick();
    Q_INVOKABLE bool outOfBounds() const;

signals:
    void flickableChanged();
    void pullDownTypeChanged();
    void dragDistanceChanged();
    void finalPositionReached();
    void animateFlick(qreal duration, qreal position);

private slots:
    void update();
    void draggingChanged();
    void inactivePositionChanged();
    void velocityChanged();
    void flickEnded();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    QObject *menu() const { return parent(); }
    qreal menuReal(const char *name) const;
    qreal contentY() const;
    void setActive(bool active);
    void inhibit();
    QQuickItem *windowItem() const;
    void watchWindow();

    QPointer<QQuickItem> m_flickable;
    QPointer<QQuickWindow> m_window;
    QList<QMetaObject::Connection> m_connections;
    QElapsedTimer m_sinceMove;
    QPointF m_releasePos;
    int m_monitor = 0; // 0 idle, 1 armed, 2 tracking
    bool m_pullDown = true;
    bool m_permitted = false;
    bool m_atFinal = false;
    qreal m_dragDistance = 0;
    qreal m_rest = 0; // the last inactive position
};

class KeelBounceEffect : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(BounceEffect)
    Q_CLASSINFO("DefaultProperty", "data")
    Q_PROPERTY(QQmlListProperty<QObject> data READ data CONSTANT)
    Q_PROPERTY(QQuickItem *flickable READ flickable WRITE setFlickable NOTIFY flickableChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    Q_PROPERTY(qreal difference READ difference NOTIFY differenceChanged)

public:
    explicit KeelBounceEffect(QObject *parent = nullptr);
    ~KeelBounceEffect() override;

    QQuickItem *flickable() const { return m_flickable; }
    void setFlickable(QQuickItem *flickable);
    bool active() const { return m_difference > 0; }
    qreal difference() const { return m_difference; }
    QQmlListProperty<QObject> data() { return QQmlListProperty<QObject>(this, &m_data); }

signals:
    void flickableChanged();
    void activeChanged();
    void differenceChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private slots:
    void watchWindow();

private:
    void cancel();
    void setDifference(qreal difference);
    qreal overscroll(bool vertical, qreal pos);
    void track(const QPointF &scenePos);

    QPointer<QQuickItem> m_flickable;
    QPointer<QQuickWindow> m_window;
    bool m_pressed = false;
    bool m_hasEdgeX = false; // at a bound, with the pointer's baseline below
    bool m_hasEdgeY = false;
    qreal m_edgeX = 0;
    qreal m_edgeY = 0;
    qreal m_difference = 0;
    QList<QObject *> m_data;
};

#endif // KEEL_PULLEYMENULOGIC_H
