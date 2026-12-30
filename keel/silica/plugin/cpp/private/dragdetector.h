// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// DragDetectorItem (Sailfish.Silica.private): tells when a drag over it
// cannot scroll its `flickable`, whose content already touches the edge the
// drag pulls away from, so that the drag can be left to what is around the
// flickable. As in Silica:
//  - it watches its own mouse events and those of the items under it (a
//    finger comes as the mouse Qt Quick makes from the touch) and takes none
//    from a child;
//  - a press clears both flags and is the point the drag is measured from;
//    a move further than the start-drag distance sets horizontalDragUnused
//    (right at the flickable's atXBeginning, left at atXEnd) or
//    verticalDragUnused (down at atYBeginning, up at atYEnd), each axis on
//    its own;
//  - a flag stays set until the release, the loss of the pointer, the next
//    press or reset();
//  - without a flickable, or while the item that holds the pointer keeps it
//    (keepMouseGrab, a view that scrolls), presses and moves do nothing.
#ifndef KEEL_DRAGDETECTOR_H
#define KEEL_DRAGDETECTOR_H

#include <QPoint>
#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelDragDetector : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(DragDetectorItem)
    Q_PROPERTY(QQuickItem *flickable READ flickable WRITE setFlickable NOTIFY flickableChanged)
    Q_PROPERTY(bool horizontalDragUnused READ horizontalDragUnused NOTIFY horizontalDragUnusedChanged)
    Q_PROPERTY(bool verticalDragUnused READ verticalDragUnused NOTIFY verticalDragUnusedChanged)

public:
    explicit KeelDragDetector(QQuickItem *parent = nullptr);

    QQuickItem *flickable() const { return m_flickable; }
    void setFlickable(QQuickItem *flickable);
    bool horizontalDragUnused() const { return m_horizontalUnused; }
    bool verticalDragUnused() const { return m_verticalUnused; }

    Q_INVOKABLE void reset();

signals:
    void flickableChanged();
    void horizontalDragUnusedChanged();
    void verticalDragUnusedChanged();

protected:
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;

private:
    void watch(QEvent *event);
    void setHorizontalUnused(bool unused);
    void setVerticalUnused(bool unused);

    QPointer<QQuickItem> m_flickable;
    QPoint m_press;
    bool m_horizontalUnused = false;
    bool m_verticalUnused = false;
};

#endif // KEEL_DRAGDETECTOR_H
