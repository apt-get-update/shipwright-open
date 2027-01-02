// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// BounceEffect, public in Sailfish.Silica (it lives in Keel.SilicaCore, which
// it and Sailfish.Silica.private re-export). API from Silica's BSD
// private/BoundsBehavior.qml: `flickable`, `active`, `difference`.
//
// Clean-room, as in Silica: from mouse and touch alike, and
// only while the view is at a bound (atYBeginning/End, atXBeginning/End):
// a press away from every bound is not recorded (a drag that starts
// mid-list never bounces), and leaving the bound cancels the effect until
// the next press. A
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
#ifndef KEEL_BOUNCEEFFECT_H
#define KEEL_BOUNCEEFFECT_H

#include <QObject>
#include <QPointer>
#include <QQmlListProperty>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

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

#endif // KEEL_BOUNCEEFFECT_H
