// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PagedView (Sailfish.Silica 1.0), native as Silica's is: a model/delegate
// view that shows one page at a time and slides between pages on a drag.
// Clean-room, from Keel's Silica spec (design/silica-spec/1-page-stack.adoc,
// "PagedView" and "PagedViewAttached"; 0-api-reference.adoc) and from how
// Silica's BSD QML uses it (private/TabView.qml, private/TabItem.qml).
//
// The C++ type is Sailfish.Silica.private's PagedViewBase, on SilicaItemBase
// (Keel's Silica::Control: `palette`, `highlighted`); qml/PagedView.qml only
// names it, as qml/SilicaControl.qml does SilicaItemBase.
//
// Rules from the spec: moveTo() bounds-checks the index and moves the way of
// the sign of (target - current), the one-argument moveTo() animates; itemAt()
// gives the current or the alternate page (the one a drag or a move slides in
// or out), else null, and makes nothing; wrapMode wraps a drag past the
// begin, the end, both or neither, and only with more than one page;
// exposedItems lists the pages shown even in part. Defaults: LeftToRight,
// AlignHCenter, AlignVCenter, Wrap, cacheSize 5, moveDuration 300,
// dragThreshold Qt's start drag distance and moveDragThreshold Screen.width / 6
// (540 / 6 without a primary screen or with an empty size; once per
// process), both read once when the view is made. The view takes the left
// button only; its contentItem is a focus scope that has the focus. The view
// lays out and drags along the
// current page's attached PagedView.direction (the view's direction until the
// page writes its own), read only when the current page changes and at an
// accepted press (interactive, more than one page; during a move animation
// the press takes the view's own direction); a change of the view's
// direction takes effect then. A press on a child is read before the child
// gets it (a child mouse filter that never takes the press).
//
// Pages come from a QQmlInstanceModel, as Qt Quick's own views take them: a
// DelegateModel the view makes for `model` and `delegate`, or the model
// itself when it is one (an ObjectModel of the app's items, as
// jolla-camera's switcher has; those all stay laid out and keep their own
// `visible`). Made ahead: the current page and the one after it, as on the
// phone (phone-values.adoc, probe pagedview); the others when a drag pulls
// them in or a move goes there. Made pages within cacheSize - 1 around the
// current one are kept, the others released after the model is done
// changing. A kept page out of sight rests where the current page does,
// visible, not exposed and culled (not drawn). The drag is a DragHandler,
// so pages keep their presses and clicks until the drag threshold. A drag
// that starts at rest and pulls in nothing here (the end of a NoWrap view)
// moves the nearest enclosing PagedView on the same axis that has a page
// there (jolla-camera's roll in its switcher).
#ifndef KEEL_PAGEDVIEW_H
#define KEEL_PAGEDVIEW_H

#include "silicaitems.h"

#include <QHash>
#include <QList>
#include <QMap>
#include <QPointer>
#include <QQmlComponent>
#include <QQuickItem>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class KeelPagedViewAttached;
class QQmlInstanceModel;
class QQmlDelegateModel;
class QQuickDragHandler;
class QVariantAnimation;

class KeelPagedView : public KeelSilicaControl
{
    Q_OBJECT
    QML_NAMED_ELEMENT(PagedViewBase)
    QML_ATTACHED(KeelPagedViewAttached)
    Q_PROPERTY(QVariant model READ model WRITE setModel NOTIFY modelChanged)
    Q_PROPERTY(QQmlComponent *delegate READ delegate WRITE setDelegate NOTIFY delegateChanged)
    Q_PROPERTY(Direction direction READ direction WRITE setDirection NOTIFY directionChanged)
    Q_PROPERTY(HorizontalAlignment horizontalAlignment READ horizontalAlignment WRITE setHorizontalAlignment
                       NOTIFY horizontalAlignmentChanged)
    Q_PROPERTY(VerticalAlignment verticalAlignment READ verticalAlignment WRITE setVerticalAlignment
                       NOTIFY verticalAlignmentChanged)
    Q_PROPERTY(WrapMode wrapMode READ wrapMode WRITE setWrapMode NOTIFY wrapModeChanged)
    Q_PROPERTY(qreal horizontalSpacing READ horizontalSpacing WRITE setHorizontalSpacing
                       NOTIFY horizontalSpacingChanged)
    Q_PROPERTY(qreal verticalSpacing READ verticalSpacing WRITE setVerticalSpacing NOTIFY verticalSpacingChanged)
    Q_PROPERTY(QQuickItem *contentItem READ contentItem CONSTANT)
    Q_PROPERTY(QQuickItem *currentItem READ currentItem NOTIFY currentItemChanged)
    Q_PROPERTY(int currentIndex READ currentIndex WRITE setCurrentIndex NOTIFY currentIndexChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool interactive READ interactive WRITE setInteractive NOTIFY interactiveChanged)
    Q_PROPERTY(int dragThreshold READ dragThreshold WRITE setDragThreshold NOTIFY dragThresholdChanged)
    Q_PROPERTY(int moveDragThreshold READ moveDragThreshold WRITE setMoveDragThreshold
                       NOTIFY moveDragThresholdChanged)
    Q_PROPERTY(bool dragging READ dragging NOTIFY draggingChanged)
    Q_PROPERTY(bool moving READ moving NOTIFY movingChanged)
    Q_PROPERTY(int moveDuration READ moveDuration WRITE setMoveDuration NOTIFY moveDurationChanged)
    Q_PROPERTY(int cacheSize READ cacheSize WRITE setCacheSize NOTIFY cacheSizeChanged)
    Q_PROPERTY(QList<QObject *> exposedItems READ exposedItems NOTIFY exposedItemsChanged)

public:
    enum Direction { LeftToRight = 0, RightToLeft = 1, TopToBottom = 2, BottomToTop = 3 };
    Q_ENUM(Direction)
    enum HorizontalAlignment { AlignLeft = 1, AlignRight = 2, AlignHCenter = 4 };
    Q_ENUM(HorizontalAlignment)
    enum VerticalAlignment { AlignTop = 32, AlignBottom = 64, AlignVCenter = 128 };
    Q_ENUM(VerticalAlignment)
    enum WrapMode { NoWrap = 0, WrapBegin = 1, WrapEnd = 2, Wrap = 3 };
    Q_ENUM(WrapMode)
    enum Transition { Animated = 0, Immediate = 1 };
    Q_ENUM(Transition)

    explicit KeelPagedView(QQuickItem *parent = nullptr);
    ~KeelPagedView() override;

    static KeelPagedViewAttached *qmlAttachedProperties(QObject *object);

    QVariant model() const { return m_modelVariant; }
    void setModel(const QVariant &model);
    QQmlComponent *delegate() const { return m_delegate; }
    void setDelegate(QQmlComponent *delegate);
    Direction direction() const { return m_direction; }
    void setDirection(Direction direction);
    HorizontalAlignment horizontalAlignment() const { return m_hAlign; }
    void setHorizontalAlignment(HorizontalAlignment alignment);
    VerticalAlignment verticalAlignment() const { return m_vAlign; }
    void setVerticalAlignment(VerticalAlignment alignment);
    WrapMode wrapMode() const { return m_wrapMode; }
    void setWrapMode(WrapMode mode);
    qreal horizontalSpacing() const { return m_hSpacing; }
    void setHorizontalSpacing(qreal spacing);
    qreal verticalSpacing() const { return m_vSpacing; }
    void setVerticalSpacing(qreal spacing);
    QQuickItem *contentItem() const { return m_content; }
    QQuickItem *currentItem() const { return m_currentItem; }
    int currentIndex() const { return m_currentIndex; }
    void setCurrentIndex(int index);
    int count() const { return m_count; }
    bool interactive() const { return m_interactive; }
    void setInteractive(bool interactive);
    int dragThreshold() const { return m_dragThreshold; }
    void setDragThreshold(int threshold);
    int moveDragThreshold() const { return m_moveDragThreshold; }
    void setMoveDragThreshold(int threshold);
    bool dragging() const { return m_dragging; }
    bool moving() const { return m_moving; }
    int moveDuration() const { return m_moveDuration; }
    void setMoveDuration(int duration);
    int cacheSize() const { return m_cacheSize; }
    void setCacheSize(int size);
    QList<QObject *> exposedItems() const { return m_exposedItems; }

    Q_INVOKABLE void moveTo(int index, KeelPagedView::Transition transition = Animated);
    Q_INVOKABLE QQuickItem *itemAt(int index) const;

signals:
    void modelChanged();
    void delegateChanged();
    void directionChanged();
    void horizontalAlignmentChanged();
    void verticalAlignmentChanged();
    void wrapModeChanged();
    void horizontalSpacingChanged();
    void verticalSpacingChanged();
    void currentItemChanged();
    void currentIndexChanged();
    void countChanged();
    void interactiveChanged();
    void dragThresholdChanged();
    void moveDragThresholdChanged();
    void draggingChanged();
    void movingChanged();
    void moveDurationChanged();
    void cacheSizeChanged();
    void distanceChanged();
    void exposedItemsChanged();

protected:
    void classBegin() override;
    void componentComplete() override;
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;

private:
    struct Page {
        QPointer<QQuickItem> item;
        int index;
        int r; // the position, in pages from the current one
    };

    // The effective direction: the current page's attached one.
    bool horizontal() const { return m_effective == LeftToRight || m_effective == RightToLeft; }
    // +1 where greater indexes lie to the right or below.
    int sign() const { return m_effective == LeftToRight || m_effective == TopToBottom ? 1 : -1; }
    qreal extent() const;
    qreal axis(int r) const { return r * sign() * extent() + m_offset; }
    int prev(int index) const;
    int next(int index) const;
    int revealing(qreal offset) const;
    QMap<int, int> wanted() const;

    void readEffectiveDirection();
    void setEffectiveDirection(Direction effective);
    void readPressDirection();
    void filterPress(const QPointF &scenePosition, quint64 timestamp);
    void contentResized();
    void attachModel(QQmlInstanceModel *model);
    void detachModel();
    void updateCount();
    void remapHeld();
    QQuickItem *acquire(int index);
    void hold(int index, QQuickItem *item);
    void releaseItem(QQuickItem *item);
    void scheduleRelease();
    void releasePages();
    void layout();
    void layoutObjects(const QMap<int, int> &wanted);
    void position();
    void positionPage(const Page &page);
    void updateAttached();
    void setCurrent(int index);
    void setCurrentItem(QQuickItem *item);
    void setOffset(qreal offset);
    void animateTo(int index, int dir);
    void finishTransition();
    void startSpring();
    void updateMoving();
    void updateHandler();

    // A drag.
    void dragActiveChanged();
    void dragTranslationChanged();
    void drag(qreal translation);
    void release(qreal velocity);
    bool takesChain(qreal offset) const;
    KeelPagedView *chainTarget(qreal offset) const;
    void beginChain();
    void endChain(qreal velocity);

    QVariant m_modelVariant;
    QPointer<QQmlComponent> m_delegate;
    QPointer<QQmlInstanceModel> m_model;
    QQmlDelegateModel *m_ownModel = nullptr;
    bool m_objectModel = false;
    Direction m_direction = LeftToRight;
    Direction m_effective = LeftToRight;
    // The press the child filter read, not read again at the handler's grab.
    bool m_pressFiltered = false;
    quint64 m_filteredPressTime = 0;
    HorizontalAlignment m_hAlign = AlignHCenter;
    VerticalAlignment m_vAlign = AlignVCenter;
    WrapMode m_wrapMode = Wrap;
    qreal m_hSpacing = 0;
    qreal m_vSpacing = 0;
    QQuickItem *m_content = nullptr;
    QPointer<QQuickItem> m_currentItem;
    int m_currentIndex = 0;
    int m_shownIndex = -1;
    int m_alternateIndex = -1;
    int m_count = 0;
    bool m_interactive = true;
    int m_dragThreshold = 0;
    int m_moveDragThreshold = 0;
    bool m_dragging = false;
    bool m_moving = false;
    int m_moveDuration = 300;
    int m_cacheSize = 5;
    QList<QObject *> m_exposedItems;

    qreal m_offset = 0;
    qreal m_dragBase = 0;
    int m_transitionFrom = -1;
    int m_transitionR = 0;
    bool m_complete = false;
    bool m_inLayout = false;
    bool m_layoutAgain = false;
    bool m_releaseScheduled = false;
    bool m_layoutScheduled = false;
    QList<Page> m_window;
    QHash<int, QPointer<QQuickItem>> m_held; // one model reference each
    QList<QPointer<QQuickItem>> m_removed;   // rows gone from the model, released later

    QQuickDragHandler *m_handler = nullptr;
    QVariantAnimation *m_animation = nullptr;
    QPointer<KeelPagedView> m_dragChain; // the enclosing view a drag was handed to
    bool m_chained = false;              // a nested view's drag moves this one
};

class KeelPagedViewAttached : public QObject
{
    Q_OBJECT
    Q_PROPERTY(KeelPagedView::Direction direction READ direction WRITE setDirection NOTIFY directionChanged)
    Q_PROPERTY(KeelPagedView *view READ view NOTIFY viewChanged)
    Q_PROPERTY(qreal contentWidth READ contentWidth NOTIFY contentWidthChanged)
    Q_PROPERTY(qreal contentHeight READ contentHeight NOTIFY contentHeightChanged)
    Q_PROPERTY(bool isCurrentItem READ isCurrentItem NOTIFY currentItemChanged)
    Q_PROPERTY(bool exposed READ exposed NOTIFY exposedChanged)

public:
    explicit KeelPagedViewAttached(QObject *attachee);

    // The view's direction until written; a write (even of the same value)
    // makes it explicit, and the view's direction no longer reaches it.
    // The view lays out and drags along its current page's direction.
    // A page made after the view's last direction write follows the view's
    // direction too, as on the phone (phone-values.adoc, probe pagedview).
    KeelPagedView::Direction direction() const;
    void setDirection(KeelPagedView::Direction direction);
    KeelPagedView *view() const { return m_view; }
    qreal contentWidth() const;
    qreal contentHeight() const;
    bool isCurrentItem() const { return m_current; }
    bool exposed() const { return m_exposed; }

    void setView(KeelPagedView *view);
    void setState(bool current, bool exposed);

signals:
    void directionChanged();
    void viewChanged();
    void contentWidthChanged();
    void contentHeightChanged();
    void currentItemChanged();
    void exposedChanged();

private:
    void findView();
    void watchView(KeelPagedView *view);

    QPointer<QQuickItem> m_item;
    QPointer<KeelPagedView> m_view;
    bool m_explicit = false;
    bool m_current = false;
    bool m_exposed = false;
    bool m_directionSet = false;
    KeelPagedView::Direction m_direction = KeelPagedView::LeftToRight;
    QMetaObject::Connection m_directionConnection;
};

#endif // KEEL_PAGEDVIEW_H
