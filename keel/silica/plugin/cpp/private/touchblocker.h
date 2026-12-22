// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TouchBlocker (Sailfish.Silica): stops input from reaching items.
// As Silica's C++ has it, the type is an item with a `target`
// (QQuickItem*, held weakly, notify targetChanged): setting it takes the
// item's event filter off the old target and installs it on the new one.
// The filter consumes the target's mouse press, move and release and its
// touch begin, update and end, and leaves the events' accepted flag as it
// is; everything else (double click, wheel, hover, touch cancel, ungrab,
// keys) reaches the target. The filter does not look at `enabled`.
// The item itself (as Silica's ApplicationWindow uses it: anchors.fill and
// `enabled`, no target) takes presses of every button, moves, releases,
// double clicks and touches on its own area by accepting them, nothing
// more: no hover, no wheel, no grab kept, so a parent may still steal.
#ifndef KEEL_TOUCHBLOCKER_H
#define KEEL_TOUCHBLOCKER_H

#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelTouchBlocker : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(TouchBlocker)
    Q_PROPERTY(QQuickItem *target READ target WRITE setTarget NOTIFY targetChanged)

public:
    explicit KeelTouchBlocker(QQuickItem *parent = nullptr);
    ~KeelTouchBlocker() override;

    QQuickItem *target() const { return m_target; }
    void setTarget(QQuickItem *target);

signals:
    void targetChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void touchEvent(QTouchEvent *event) override;

private:
    QPointer<QQuickItem> m_target;
};

#endif // KEEL_TOUCHBLOCKER_H
