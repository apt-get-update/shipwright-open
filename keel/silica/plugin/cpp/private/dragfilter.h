// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// DragFilter (Sailfish.Silica.private), attached to a pressable item. API
// inferred from Silica's BSD QML (BackgroundItem, Button, Switch, TextSwitch,
// SliderBase): begin(x, y) on press, end() on cancel, cancelClick(),
// `canceled`, `screenMargin`, `orientations`. Clean-room behaviour, as in
// Silica:
//  - between begin() and the release, a pointer movement further than twice
//    the start-drag distance along one of `orientations` (default horizontal
//    and vertical) cancels the press feedback (`canceled` becomes true), so
//    that a press that turns into a page swipe or a scroll does not stay
//    highlighted. A single orientation follows the screen: with the window
//    turned by 90 or 270 degrees it tests the other window axis;
//  - a press or a release within `screenMargin` of any edge of the window
//    item (the full-screen ApplicationWindow, not the pressed item) cancels
//    at once: edge swipes start there;
//  - on release, a canceled item that still has the pointer lets go of it,
//    so no click follows; then the filter ends and `canceled` clears;
//  - cancelClick() lets go of the pointer the same way, without `canceled`.
// The filter sits on the nearest window item above the attachee (Window,
// the ApplicationWindow's root; no window item, or one in another window:
// no filter) and sees the mouse
// press, move and release of the items under it, also after a parent such
// as a Flickable took the press. A finger reaches it as the mouse Qt Quick
// makes from the touch.
#ifndef KEEL_DRAGFILTER_H
#define KEEL_DRAGFILTER_H

#include <QObject>
#include <QPointF>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

class KeelWindowItem;

class KeelDragFilterAttached : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool canceled READ canceled NOTIFY canceledChanged)
    Q_PROPERTY(qreal screenMargin READ screenMargin WRITE setScreenMargin NOTIFY screenMarginChanged)
    Q_PROPERTY(int orientations READ orientations WRITE setOrientations NOTIFY orientationsChanged)

public:
    explicit KeelDragFilterAttached(QObject *attachee);

    bool canceled() const { return m_canceled; }
    qreal screenMargin() const { return m_screenMargin; }
    void setScreenMargin(qreal margin);
    int orientations() const { return m_orientations; }
    void setOrientations(int orientations);

    Q_INVOKABLE void begin(qreal x, qreal y);
    Q_INVOKABLE void end();
    Q_INVOKABLE void cancelClick();

signals:
    void canceledChanged();
    void screenMarginChanged();
    void orientationsChanged();

public:
    // Called by the window item (KeelWindowItem) between begin() and end().
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void setCanceled(bool canceled);
    bool atEdge(const QPointF &scenePos) const;
    void move(const QPointF &scenePos);
    void release(QQuickItem *watched, const QPointF &scenePos);

    QPointer<QQuickItem> m_item;
    QPointer<KeelWindowItem> m_windowItem;
    QPointF m_start;
    bool m_active = false;
    bool m_canceled = false;
    qreal m_screenMargin = 0;
    int m_orientations = Qt::Horizontal | Qt::Vertical;
};

class KeelDragFilter : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(DragFilter)
    QML_UNCREATABLE("DragFilter is an attached property")
    QML_ATTACHED(KeelDragFilterAttached)

public:
    static KeelDragFilterAttached *qmlAttachedProperties(QObject *object)
    {
        return new KeelDragFilterAttached(object);
    }
};

#endif // KEEL_DRAGFILTER_H
