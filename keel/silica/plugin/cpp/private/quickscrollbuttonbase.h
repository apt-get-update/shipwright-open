// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// QuickScrollButtonBase (Sailfish.Silica.private): the pressable base of
// Silica's BSD private/QuickScrollButton.qml, the arrows that show while a
// list is flicked. It only reports `pressed` and clicked(); the QML scrolls.
// As in Silica:
//  - while enabled it watches the events of its flickable's window, so it
//    sees a press before the gliding list does, which stops on that press
//    and keeps it. Every event is passed on;
//  - a press inside sets `pressed`. A move up or down further than the
//    start-drag distance ends it for good; sideways there is no limit. Other
//    fingers are ignored;
//  - a release inside emits clicked(), while `pressed` is still true. The
//    button then takes the grab, so that the list does nothing with that
//    release;
//  - the loss of the touch, or being disabled, ends the press without a click.
// Not as in Silica: there, a tap on something that covers the list (a player
// bar docked over its end) is a click too, and the list jumps. Here the list,
// an item in it or its scrollbar must hold the press.
#ifndef KEEL_QUICKSCROLLBUTTONBASE_H
#define KEEL_QUICKSCROLLBUTTONBASE_H

#include "silicaitems.h"

#include <QPointF>
#include <QPointerEvent>
#include <QPointer>
#include <QQuickWindow>

class KeelQuickScrollButtonBase : public KeelSilicaControl
{
    Q_OBJECT
    QML_NAMED_ELEMENT(QuickScrollButtonBase)
    Q_PROPERTY(bool pressed READ pressed NOTIFY pressedChanged)
    Q_PROPERTY(QQuickItem *flickable READ flickable WRITE setFlickable NOTIFY flickableChanged)

public:
    explicit KeelQuickScrollButtonBase(QQuickItem *parent = nullptr);

    bool pressed() const { return m_pressed; }
    QQuickItem *flickable() const { return m_flickable; }
    void setFlickable(QQuickItem *flickable);

signals:
    void pressedChanged();
    void flickableChanged();
    void clicked();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;

private:
    void watchWindow();
    void setPressed(bool pressed);
    void press(const QPointF &windowPos, int point);
    void move(const QPointF &windowPos);
    void release(QPointerEvent *event, const QEventPoint &point);
    bool belongsToList(QQuickItem *item) const;

    QPointer<QQuickItem> m_flickable;
    QPointer<QQuickWindow> m_window;
    QPointF m_pressPos;
    int m_point = -1; // the finger that pressed; MousePoint for the mouse, -1 for none
    bool m_pressed = false;
};

#endif // KEEL_QUICKSCROLLBUTTONBASE_H
