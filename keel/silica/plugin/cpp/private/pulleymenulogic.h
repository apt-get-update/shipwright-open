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
//  - dragDistance, as in Silica: while the menu is active, how far the
//    flickable is from the menu's inactive position (either way); 0 while
//    the menu is not active;
//  - `active`, as in Silica, is the logic's alone to change, on contentY
//    changes only (no reaction to moving or movementEnded): the menu is
//    wanted while it is enabled and visible and contentY is past the
//    inactive position on the menu side (a push-up menu also needs a
//    content column with some height). It turns active when wanted while
//    the view is dragged (a flick or an animation never opens it), and
//    inactive as soon as it is not wanted. The window filter below is there
//    only while the logic has the menu active. dragDistanceChanged comes
//    with each change while active, and with the one that ends it; a page
//    clamp (below) ends the change where it moves contentY;
//  - finalPositionReached() when a drag reaches the menu's final position;
//  - outOfBounds(), as in Silica: whether the pointer, carried on from where
//    it was let go at the flickable's velocity for the time since its last
//    move, ends within Theme.paddingMedium of (or past) the window edge on
//    the menu's far side;
//  - monitorFlick(), as in Silica: arms a watch on the flick that follows.
//    Once the flick is faster than the menu's _snapCalculationVelocity, the
//    first velocity change below it projects where the flick will come to
//    rest (contentY + v|v/deceleration|/2 - 7 px towards the motion); when
//    that is above the inactive position by less than the menu's
//    _snapThreshold, animateFlick() takes the flickable there, in
//    sqrt(2 * distance / deceleration) seconds. flickEnded disarms it. As in
//    Silica (and measured on the phone), that one comparison serves both
//    menus: a pull-down flick is cut when it would carry a little way into
//    the menu, a push-up flick when it would stop a little short of it;
//  - the properties it reads are looked up once, when the flickable is set
//    (the content handler runs on every frame of a flick);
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
// BounceEffect, clean-room, as in Silica: from mouse and touch alike, and
// only while the view is at a bound (atYBeginning/End, atXBeginning/End):
// a press away from every bound is not recorded (a drag that starts
// mid-list never bounces), and leaving the bound cancels the effect. A
// recorded press inside the view sets the baseline to the press point and
// arms the effect until the release; the overscroll is the pointer's travel
// from the baseline beyond the bound. Once that reaches the start
// drag distance D the effect is `active`, `difference` is the excess, and
// the baseline moves to the pointer shifted on along the drag by that
// excess; from then on `difference` is the plain travel from the new
// baseline (0 back from it: with a large first step it jumps, as native
// does). `active` holds until the release (or a cancel), even at 0. An axis bounces
// when the view flicks along it, or its content size is not the view's; on
// a view whose content fits, only towards a pulley menu that is there
// (pullDownMenu at the top, pushUpMenu at the bottom); sideways only when
// the content is wider than the view, and then the larger of the two
// overscrolls counts. Only a visible, enabled, interactive view bounces:
// one that stops being so cancels the bounce.
#ifndef KEEL_PULLEYMENULOGIC_H
#define KEEL_PULLEYMENULOGIC_H

#include <QElapsedTimer>
#include <QMetaProperty>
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
    qreal dragDistance() const;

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
    // What the logic reads of its flickable and of its menu, looked up once.
    enum ViewProperty {
        ContentY, Dragging, Moving, FlickingVertically, ContentHeight, OriginY,
        PullDownMenu, PushUpMenu, VerticalVelocity, FlickDeceleration, ViewPropertyCount
    };
    enum MenuProperty {
        Active, InactivePosition, FinalPosition, MaxDragPosition, ActivationPermitted,
        ActivationInhibited, SnapThreshold, SnapCalculationVelocity,
        Enabled, Visible, ContentColumn, ChangingListView, MenuPropertyCount
    };

    QObject *menu() const { return parent(); }
    void lookUpProperties() const;
    QVariant view(ViewProperty p) const;
    QVariant menuValue(MenuProperty p) const;
    void setMenuValue(MenuProperty p, const QVariant &value);
    qreal menuReal(MenuProperty p) const { return menuValue(p).toReal(); }
    qreal contentY() const;
    bool wanted(qreal y, qreal inactive) const;
    void setActive(bool active);
    void inhibit();
    QQuickItem *windowItem() const;
    void watchWindow();

    QPointer<QQuickItem> m_flickable;
    QPointer<QQuickWindow> m_window;
    QList<QMetaObject::Connection> m_connections;
    // Looked up again only if the object's type changes (a cheap pointer test).
    mutable QMetaProperty m_view[ViewPropertyCount];
    mutable QMetaProperty m_menu[MenuPropertyCount];
    mutable const QMetaObject *m_viewMeta = nullptr;
    mutable const QMetaObject *m_menuMeta = nullptr;
    QElapsedTimer m_sinceMove;
    QPointF m_releasePos;
    int m_monitor = 0; // 0 idle, 1 armed, 2 tracking
    bool m_pullDown = true;
    bool m_permitted = false;
    bool m_atFinal = false;
    bool m_registered = false; // the window filter, while the logic has the menu active
    bool m_updating = false;   // re-entrancy guard of the content handler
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
    bool active() const { return m_active; }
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
    qreal overscroll(bool vertical, qreal pos, int *direction) const;
    bool atBound() const;
    void press(const QPointF &scenePos);
    void track(const QPointF &scenePos);

    QPointer<QQuickItem> m_flickable;
    QPointer<QQuickWindow> m_window;
    bool m_pressed = false;
    bool m_active = false;
    QPointF m_pressPos;  // flickable coordinates, at the last press
    QPointF m_baseline;  // where the overscroll counts from
    qreal m_difference = 0;
    QList<QObject *> m_data;
};

#endif // KEEL_PULLEYMENULOGIC_H
