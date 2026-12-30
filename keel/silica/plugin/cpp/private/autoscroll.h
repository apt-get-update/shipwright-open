// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Attached scrolling helpers, public in Sailfish.Silica (they live in
// Keel.SilicaCore, which it and Sailfish.Silica.private re-export); used by
// Silica's BSD ContextMenu.qml and private/TextBase.qml. Clean-room.
//
// VerticalAutoScroll / HorizontalAutoScroll (attached): keep the attachee
//   (`keepVisible`) and its `cursorRectangle` (item coordinates) in view in
//   the flickable around it, with `topMargin`/`bottomMargin` (or
//   `leftMargin`/`rightMargin`) of free room. The flickable is the nearest
//   one that can move on the axis; one that declares
//   `__silica_hidden_flickable` is passed over. A scroll follows a new
//   cursor rectangle, a new size of the attachee or of the view, and
//   fixup() or scroll(); a movement by hand stops the following. With
//   `restorePosition` the view goes back towards where it was as room
//   allows; with `modal` it cannot be dragged meanwhile.
//
// KeelAutoScrollController: one for each flickable, made by the first
//   attached object that finds it: works out where to go, once per event
//   loop turn. private/AutoScrollController.qml, which derives from it,
//   moves the flickable.
#ifndef KEEL_AUTOSCROLL_H
#define KEEL_AUTOSCROLL_H

#include <QList>
#include <QPointer>
#include <QQmlListProperty>
#include <QQuickItem>
#include <QRectF>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class KeelAutoScrollController;

class KeelAutoScrollAttached : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool keepVisible READ keepVisible WRITE setKeepVisible NOTIFY keepVisibleChanged)
    Q_PROPERTY(QRectF cursorRectangle READ cursorRectangle WRITE setCursorRectangle RESET resetCursorRectangle NOTIFY cursorRectangleChanged)
    Q_PROPERTY(bool hasCursor READ hasCursor NOTIFY hasCursorChanged)
    Q_PROPERTY(bool animated READ animated WRITE setAnimated NOTIFY animatedChanged)
    Q_PROPERTY(bool modal READ modal WRITE setModal NOTIFY modalChanged)
    Q_PROPERTY(bool restorePosition READ restorePosition WRITE setRestorePosition NOTIFY restorePositionChanged)
    Q_PROPERTY(qreal topMargin READ topMargin WRITE setTopMargin NOTIFY topMarginChanged)
    Q_PROPERTY(qreal bottomMargin READ bottomMargin WRITE setBottomMargin NOTIFY bottomMarginChanged)
    Q_PROPERTY(qreal leftMargin READ leftMargin WRITE setLeftMargin NOTIFY leftMarginChanged)
    Q_PROPERTY(qreal rightMargin READ rightMargin WRITE setRightMargin NOTIFY rightMarginChanged)

public:
    KeelAutoScrollAttached(QQuickItem *item, Qt::Orientation orientation);
    ~KeelAutoScrollAttached() override;

    // Null, with a warning, for an attachee that is no Item.
    static KeelAutoScrollAttached *attach(QObject *attachee, Qt::Orientation orientation);

    bool keepVisible() const { return m_keepVisible; }
    void setKeepVisible(bool keep);
    QRectF cursorRectangle() const { return m_rect; }
    void setCursorRectangle(const QRectF &rect);
    void resetCursorRectangle();
    bool hasCursor() const { return m_hasCursor; }
    bool animated() const { return m_animated; }
    void setAnimated(bool a) { if (a != m_animated) { m_animated = a; emit animatedChanged(); } }
    bool modal() const { return m_modal; }
    void setModal(bool m);
    bool restorePosition() const { return m_restore; }
    void setRestorePosition(bool r) { if (r != m_restore) { m_restore = r; emit restorePositionChanged(); } }
    qreal topMargin() const { return m_margins[0]; }
    void setTopMargin(qreal m) { setMargin(0, m, &KeelAutoScrollAttached::topMarginChanged); }
    qreal bottomMargin() const { return m_margins[1]; }
    void setBottomMargin(qreal m) { setMargin(1, m, &KeelAutoScrollAttached::bottomMarginChanged); }
    qreal leftMargin() const { return m_margins[2]; }
    void setLeftMargin(qreal m) { setMargin(2, m, &KeelAutoScrollAttached::leftMarginChanged); }
    qreal rightMargin() const { return m_margins[3]; }
    void setRightMargin(qreal m) { setMargin(3, m, &KeelAutoScrollAttached::rightMarginChanged); }

    Q_INVOKABLE void fixup() { schedule(false); }
    Q_INVOKABLE void scroll() { schedule(m_animated); }

    // For the controller.
    QQuickItem *item() const { return m_item; }
    Qt::Orientation orientation() const { return m_orientation; }
    void stopFollowing() { m_followItem = m_followCursor = false; }
    // Where the view should be to show the cursor, then the item: `position`
    // when they are in view. `rest` is where restorePosition goes back to.
    qreal place(QQuickItem *content, qreal viewSize, qreal position, qreal rest) const;

signals:
    void keepVisibleChanged();
    void cursorRectangleChanged();
    void hasCursorChanged();
    void animatedChanged();
    void modalChanged();
    void restorePositionChanged();
    void topMarginChanged();
    void bottomMarginChanged();
    void leftMarginChanged();
    void rightMarginChanged();

private:
    void setMargin(int i, qreal m, void (KeelAutoScrollAttached::*notify)())
    {
        if (qFuzzyCompare(m_margins[i] + 1, m + 1))
            return;
        m_margins[i] = m;
        emit(this->*notify)();
    }
    QQuickItem *findFlickable() const;
    // Joins or leaves the flickable's controller; true when that changed.
    bool update();
    void itemResized();
    void schedule(bool animated);

    QPointer<QQuickItem> m_item;
    QPointer<KeelAutoScrollController> m_controller;
    Qt::Orientation m_orientation;
    QRectF m_rect;
    bool m_hasCursor = false;
    bool m_keepVisible = false;
    bool m_animated = true;
    bool m_modal = false;
    bool m_restore = false;
    bool m_empty = true; // the item's size
    // Off from a movement by hand on.
    bool m_followItem = false;
    bool m_followCursor = false;
    qreal m_margins[4] = {};
};

class KeelAutoScrollController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(KeelAutoScrollController)
    Q_CLASSINFO("DefaultProperty", "data")
    Q_PROPERTY(QQuickItem *flickable READ flickable CONSTANT)
    Q_PROPERTY(QQuickItem *horizontalScrollItem READ horizontalScrollItem NOTIFY horizontalScrollItemChanged)
    Q_PROPERTY(QQuickItem *verticalScrollItem READ verticalScrollItem NOTIFY verticalScrollItemChanged)
    Q_PROPERTY(bool active READ isActive NOTIFY activeChanged)
    Q_PROPERTY(bool modal READ isModal NOTIFY modalChanged)
    Q_PROPERTY(QQmlListProperty<QObject> data READ data)

public:
    explicit KeelAutoScrollController(QObject *parent = nullptr);

    // The flickable's controller, made the first time.
    static KeelAutoScrollController *of(QQuickItem *flickable, QQmlEngine *engine);

    QQuickItem *flickable() const { return m_flickable; }
    QQuickItem *horizontalScrollItem() const { return m_axes[0].followed; }
    QQuickItem *verticalScrollItem() const { return m_axes[1].followed; }
    bool isActive() const { return m_active; }
    bool isModal() const { return m_modal; }
    QQmlListProperty<QObject> data() { return QQmlListProperty<QObject>(this, &m_data); }

    Q_INVOKABLE void scheduleHorizontalScroll() { schedule(Qt::Horizontal, false); }
    Q_INVOKABLE void scheduleVerticalScroll() { schedule(Qt::Vertical, false); }

    void join(KeelAutoScrollAttached *scroll);
    void leave(KeelAutoScrollAttached *scroll);
    void schedule(Qt::Orientation orientation, bool animated);
    void refresh();

signals:
    void horizontalScrollItemChanged();
    void verticalScrollItemChanged();
    void activeChanged();
    void modalChanged();
    void scrollHorizontally(qreal x, bool animated);
    void scrollVertically(qreal y, bool animated);

private slots:
    void movementStarted();
    void movementEnded();

private:
    struct Axis
    {
        // Those that work now; the first one's outermost is followed.
        QList<KeelAutoScrollAttached *> scrolls;
        QPointer<QQuickItem> followed;
        QTimer viewSettled;
        qreal rest = 0;
        bool pending = false;
        bool animated = false;
    };

    void setFlickable(QQuickItem *flickable);
    Axis &axis(Qt::Orientation o) { return m_axes[o == Qt::Vertical ? 1 : 0]; }
    qreal position(Qt::Orientation orientation) const;
    void viewResized(Qt::Orientation orientation);
    // `scroll` and the ones around it, from the inside out.
    QList<KeelAutoScrollAttached *> around(KeelAutoScrollAttached *scroll);
    // The followed one and those inside it, from the inside out.
    QList<KeelAutoScrollAttached *> chain(Qt::Orientation orientation);
    void scrollNow(Qt::Orientation orientation);

    QPointer<QQuickItem> m_flickable;
    QList<QObject *> m_data;
    Axis m_axes[2];
    bool m_active = false;
    bool m_modal = false;
};

class KeelVerticalAutoScroll : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(VerticalAutoScroll)
    QML_UNCREATABLE("VerticalAutoScroll is an attached property")
    QML_ATTACHED(KeelAutoScrollAttached)

public:
    static KeelAutoScrollAttached *qmlAttachedProperties(QObject *object)
    {
        return KeelAutoScrollAttached::attach(object, Qt::Vertical);
    }
};

class KeelHorizontalAutoScroll : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(HorizontalAutoScroll)
    QML_UNCREATABLE("HorizontalAutoScroll is an attached property")
    QML_ATTACHED(KeelAutoScrollAttached)

public:
    static KeelAutoScrollAttached *qmlAttachedProperties(QObject *object)
    {
        return KeelAutoScrollAttached::attach(object, Qt::Horizontal);
    }
};

#endif // KEEL_AUTOSCROLL_H
