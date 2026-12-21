// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TouchBlocker (Sailfish.Silica): stops input from reaching items.
// As Silica's C++ has it, the type is an item with a `target`
// (QQuickItem*, notify targetChanged): setting it takes the item's event
// filter off the old target and installs it on the new one. While the
// TouchBlocker is enabled, the filter consumes the target's pointer input
// (mouse press, move, release and double click, touch begin, update and
// end, wheel, hover enter and move); ungrabs, touch cancels and hover
// leaves still pass, so the target never keeps a stale press or hover.
// The item itself, as Silica's ApplicationWindow uses it (anchors.fill and
// `enabled`, no target), accepts every press, hover and wheel over its
// area and keeps its press from being stolen.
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
    void wheelEvent(QWheelEvent *event) override;
    void hoverEnterEvent(QHoverEvent *event) override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    QPointer<QQuickItem> m_target;
};

#endif // KEEL_TOUCHBLOCKER_H
