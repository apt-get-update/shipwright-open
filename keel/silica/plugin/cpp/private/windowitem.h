// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Window (Sailfish.Silica.private): Silica's window item, the root of an
// ApplicationWindow. Keel's type carries only its child mouse filter; the
// window's own properties (orientation, background, cover) stay in
// ApplicationWindow.qml, and no name is declared in both. It has none of
// the native scene-change side effects (window objectName, window
// properties), so it can be nested in tests.
// Clean-room behaviour, as in Silica:
//  - the item filters the mouse events of the items under it (Qt calls the
//    filter only for descendants). It looks at mouse press, release, move
//    and ungrab only, hands each to every object in its filter list (as
//    `eventFilter(item, event)`) and never consumes one; every other event,
//    touch included, goes to no filter;
//  - objects join the list and leave it again (DragFilter does, between
//    begin() and end(), on the nearest window item above it); the list is
//    copied first, so a filter may leave it while it looks at the event;
//    an object that is destroyed leaves it;
//  - with nested window items both see an event, each hands it only to its
//    own list.
// The item takes no touch, so a finger reaches the filter only as the
// mouse Qt Quick makes from a single touch point.
#ifndef KEEL_WINDOWITEM_H
#define KEEL_WINDOWITEM_H

#include <QList>
#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelWindowItem : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Window)

public:
    explicit KeelWindowItem(QQuickItem *parent = nullptr);

    // The enclosing window item of `item` (`item` itself excluded), or null.
    static KeelWindowItem *of(const QQuickItem *item);

    void addChildMouseFilter(QObject *filter);
    void removeChildMouseFilter(QObject *filter);

protected:
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;

private:
    QList<QPointer<QObject>> m_filters;
};

#endif // KEEL_WINDOWITEM_H
