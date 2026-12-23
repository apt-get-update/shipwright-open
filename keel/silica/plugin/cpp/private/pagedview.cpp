// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see pagedview.h.

#include "pagedview.h"

#include <QtQmlModels/private/qqmldelegatemodel_p.h>
#include <QtQmlModels/private/qqmlobjectmodel_p.h>
#include <QtQuick/private/qquickdraghandler_p.h>
#include <QtQuick/private/qquickitem_p.h>
#include <QtQuick/private/qquickpointerhandler_p.h>
#include <QEventPoint>
#include <QPointingDevice>
#include <QMouseEvent>
#include <QTouchEvent>

#include <QEasingCurve>
#include <QGuiApplication>
#include <QJSValue>
#include <QMetaMethod>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlInfo>
#include <QQmlListReference>
#include <QScreen>
#include <QStyleHints>
#include <QVariantAnimation>
#include <QtQml/qqml.h>

namespace {
// A release faster than this (px/s) towards a page moves to it.
constexpr qreal flickVelocity = 600;

// Silica's Screen.width: the primary screen's shorter side, 540 without a
// screen or when its width or height is not above 0. Computed on first use,
// once per process and shared by every engine; never updated
// (1-page-stack.adoc, PagedView "Defaults", ANSWERED B18).
int screenWidth()
{
    static const int width = [] {
        const QScreen *screen = QGuiApplication::primaryScreen();
        const QSize size = screen ? screen->size() : QSize();
        return size.width() > 0 && size.height() > 0 ? qMin(size.width(), size.height()) : 540;
    }();
    return width;
}
} // namespace

// ---------------------------------------------------------------------------
// The view
// ---------------------------------------------------------------------------

KeelPagedView::KeelPagedView(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
    setClip(true);
    // Both thresholds read once, here: they follow no later style-hint or
    // screen change. moveDragThreshold is Screen.width / 6, Silica's Screen
    // width being the primary screen's shorter side (screen.cpp).
    // 540 without a primary screen or with an empty size (1-page-stack.adoc,
    // PagedView "Defaults", ANSWERED B18).
    m_dragThreshold = QGuiApplication::styleHints()->startDragDistance();
    m_moveDragThreshold = screenWidth() / 6;
    // The left button only (Silica's Control base takes them all), and child
    // presses seen first (childMouseEventFilter).
    setAcceptedMouseButtons(Qt::LeftButton);
    setFiltersChildMouseEvents(true);
    // The view's size, bound: a view may lay its contentItem out itself
    // (Silica's TabView binds contentItem.y and .height).
    m_content = new QQuickItem(this);
    // A focus scope that has the focus inside the view's own.
    m_content->setFlag(QQuickItem::ItemIsFocusScope);
    m_content->setFocus(true);
    m_content->bindableWidth().setBinding([this] { return bindableWidth().value(); });
    m_content->bindableHeight().setBinding([this] { return bindableHeight().value(); });
    connect(m_content, &QQuickItem::widthChanged, this, &KeelPagedView::contentResized);
    connect(m_content, &QQuickItem::heightChanged, this, &KeelPagedView::contentResized);

    m_handler = new QQuickDragHandler;
    m_handler->setTarget(nullptr);
    // As a DragHandler declared inside the view: through the item's `data`.
    QQmlListReference(this, "data").append(m_handler);
    connect(m_handler, &QQuickPointerHandler::activeChanged, this, &KeelPagedView::dragActiveChanged);
    connect(m_handler, &QQuickDragHandler::translationChanged, this, &KeelPagedView::dragTranslationChanged);
    // Each drag starts along the direction read at the press, before the
    // axis decides the drag. A press on a child is read by the child filter,
    // before the child gets it; a press on the view itself here, at the
    // handler's first, passive grab (which comes after the children). The
    // filter's press is not read again: a child's press handler may have
    // written the page's direction since.
    connect(m_handler, &QQuickPointerHandler::grabChanged, this,
            [this](QPointingDevice::GrabTransition transition, QEventPoint point) {
                if (transition != QPointingDevice::GrabPassive || m_handler->active())
                    return;
                const bool filtered = m_pressFiltered && point.pressTimestamp() == m_filteredPressTime;
                m_pressFiltered = false;
                if (!filtered)
                    readPressDirection();
            });
    updateHandler();

    m_animation = new QVariantAnimation(this);
    m_animation->setEasingCurve(QEasingCurve::InOutQuad);
    m_animation->setDuration(m_moveDuration);
    connect(m_animation, &QVariantAnimation::valueChanged, this, [this](const QVariant &value) {
        if (m_animation->state() == QAbstractAnimation::Running)
            setOffset(value.toReal());
    });
    connect(m_animation, &QAbstractAnimation::stateChanged, this,
            [this](QAbstractAnimation::State state, QAbstractAnimation::State) {
                if (state == QAbstractAnimation::Stopped)
                    finishTransition();
                updateMoving();
            });
    connect(m_animation, &QAbstractAnimation::finished, this, [this] { setOffset(0); });
}

KeelPagedView::~KeelPagedView()
{
    m_animation->disconnect(this);
    m_handler->disconnect(this);
    if (m_model) {
        m_model->disconnect(this);
        if (!m_ownModel) {
            for (const QPointer<QQuickItem> &item : std::as_const(m_held)) {
                if (item)
                    m_model->release(item);
            }
            for (const QPointer<QQuickItem> &item : std::as_const(m_removed)) {
                if (item)
                    m_model->release(item);
            }
        }
    }
    m_held.clear();
    m_removed.clear();
    delete m_ownModel;
}

KeelPagedViewAttached *KeelPagedView::qmlAttachedProperties(QObject *object)
{
    return new KeelPagedViewAttached(object);
}

void KeelPagedView::classBegin()
{
    KeelSilicaControl::classBegin();
}

void KeelPagedView::componentComplete()
{
    KeelSilicaControl::componentComplete();
    if (m_ownModel)
        m_ownModel->componentComplete();
    updateCount();
    m_complete = true;
    if (m_count > 0)
        setCurrent(qBound(0, m_currentIndex, m_count - 1));
    layout();
}

// The effective direction: the current page's attached PagedView.direction,
// the view's own without a current page.
void KeelPagedView::readEffectiveDirection()
{
    Direction effective = m_direction;
    if (m_currentItem) {
        if (auto *attached = qobject_cast<KeelPagedViewAttached *>(
                    qmlAttachedPropertiesObject<KeelPagedView>(m_currentItem, false)))
            effective = attached->direction();
    }
    setEffectiveDirection(effective);
}

void KeelPagedView::setEffectiveDirection(Direction effective)
{
    if (effective == m_effective)
        return;
    m_effective = effective;
    updateHandler();
    layout(); // the axis or the sides of the pages around the current one
}

// An accepted press (interactive, more than one page): the current page's
// direction at rest; the view's own `direction` while a move animation runs
// (1-page-stack.adoc, PagedView, CORRECTED B16 (b)).
void KeelPagedView::readPressDirection()
{
    if (!m_interactive || m_count <= 1)
        return;
    if (m_animation->state() == QAbstractAnimation::Running)
        setEffectiveDirection(m_direction);
    else
        readEffectiveDirection();
}

// Every left press offered to a descendant inside the view is read here,
// before the child gets it, also when the child then takes it; the filter
// never takes the press itself (1-page-stack.adoc, PagedView, CORRECTED B16
// (a)). A finger counts as well (ANSWERED B18: Silica sees it as the
// synthesised mouse press): the first point of a TouchBegin, read here even
// when Qt hands the filter no synthesised mouse press after it. Moves and
// releases stay with the drag handler.
bool KeelPagedView::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    if (event->type() == QEvent::MouseButtonPress) {
        const auto *mouse = static_cast<QMouseEvent *>(event);
        if (mouse->button() == Qt::LeftButton)
            filterPress(mouse->scenePosition(), mouse->timestamp());
    } else if (event->type() == QEvent::TouchBegin) {
        const auto *touch = static_cast<QTouchEvent *>(event);
        if (!touch->points().isEmpty())
            filterPress(touch->points().first().scenePosition(), touch->timestamp());
    }
    return KeelSilicaControl::childMouseEventFilter(item, event);
}

// One press read once: a finger reaches the filter as a TouchBegin and then
// maybe as its synthesised mouse press, both of the same time.
void KeelPagedView::filterPress(const QPointF &scenePosition, quint64 timestamp)
{
    if (!contains(mapFromScene(scenePosition)))
        return;
    if (m_pressFiltered && m_filteredPressTime == timestamp)
        return;
    m_pressFiltered = true;
    m_filteredPressTime = timestamp;
    readPressDirection();
}

void KeelPagedView::contentResized()
{
    position();
    updateAttached();
}

// ---------------------------------------------------------------------------
// Properties
// ---------------------------------------------------------------------------

void KeelPagedView::setModel(const QVariant &model)
{
    QVariant value = model;
    if (value.metaType() == QMetaType::fromType<QJSValue>())
        value = value.value<QJSValue>().toVariant();
    if (m_modelVariant == value)
        return;
    m_modelVariant = value;

    detachModel();
    if (auto *instance = qobject_cast<QQmlInstanceModel *>(qvariant_cast<QObject *>(value))) {
        // The app's own: an ObjectModel (its items), or a DelegateModel.
        delete m_ownModel;
        m_ownModel = nullptr;
        attachModel(instance);
    } else {
        if (!m_ownModel) {
            m_ownModel = new QQmlDelegateModel(qmlContext(this), this);
            if (m_delegate)
                m_ownModel->setDelegate(m_delegate);
            if (m_complete)
                m_ownModel->componentComplete();
        }
        m_ownModel->setModel(value);
        attachModel(m_ownModel);
    }
    emit modelChanged();
    if (m_complete) {
        updateCount();
        if (m_count > 0)
            setCurrent(qBound(0, m_currentIndex, m_count - 1));
        layout();
    }
}

void KeelPagedView::attachModel(QQmlInstanceModel *model)
{
    m_model = model;
    m_objectModel = !qobject_cast<QQmlDelegateModel *>(model);
    connect(model, &QQmlInstanceModel::countChanged, this, [this] {
        updateCount();
    });
    connect(model, &QQmlInstanceModel::modelUpdated, this, [this] {
        if (!m_complete)
            return;
        const int count = m_count;
        updateCount(); // lays out when the count changed
        if (count == m_count)
            layout();
    });
    // A page made later than asked for (inside another incubation: a
    // PagedView in a page that loads in the background).
    connect(model, &QQmlInstanceModel::createdItem, this, [this] {
        if (!m_complete || m_layoutScheduled)
            return;
        m_layoutScheduled = true;
        QMetaObject::invokeMethod(this, [this] {
            m_layoutScheduled = false;
            layout();
        }, Qt::QueuedConnection);
    });
    // The page's view before its bindings first run (PagedView.contentWidth).
    connect(model, &QQmlInstanceModel::initItem, this, [this](int, QObject *object) {
        if (auto *item = qobject_cast<QQuickItem *>(object)) {
            item->setParentItem(m_content);
            if (auto *attached = qobject_cast<KeelPagedViewAttached *>(
                        qmlAttachedPropertiesObject<KeelPagedView>(item, true)))
                attached->setView(this);
        }
    });
}

void KeelPagedView::detachModel()
{
    if (!m_model)
        return;
    m_model->disconnect(this);
    for (const QPointer<QQuickItem> &item : std::as_const(m_held))
        releaseItem(item);
    for (const QPointer<QQuickItem> &item : std::as_const(m_removed))
        releaseItem(item);
    m_held.clear();
    m_removed.clear();
    m_window.clear();
    m_model = nullptr;
    m_objectModel = false;
}

void KeelPagedView::setDelegate(QQmlComponent *delegate)
{
    if (delegate == m_delegate)
        return;
    m_delegate = delegate;
    if (!m_model || m_ownModel) {
        if (!m_ownModel) {
            m_ownModel = new QQmlDelegateModel(qmlContext(this), this);
            if (m_complete)
                m_ownModel->componentComplete();
            attachModel(m_ownModel);
        }
        // The old delegate's pages go first.
        for (const QPointer<QQuickItem> &item : std::as_const(m_held))
            releaseItem(item);
        m_held.clear();
        m_window.clear();
        m_ownModel->setDelegate(delegate);
    }
    emit delegateChanged();
    if (m_complete) {
        updateCount();
        layout();
    }
}

void KeelPagedView::setDirection(Direction direction)
{
    if (direction == m_direction)
        return;
    m_direction = direction;
    emit directionChanged();
    // Non-explicit attached directions follow the view's (pagedview.h). The
    // view itself reads the current page's at the next accepted press or
    // current-item change, not here (no re-read, no new layout).
}

void KeelPagedView::setHorizontalAlignment(HorizontalAlignment alignment)
{
    if (alignment == m_hAlign)
        return;
    m_hAlign = alignment;
    position();
    emit horizontalAlignmentChanged();
}

void KeelPagedView::setVerticalAlignment(VerticalAlignment alignment)
{
    if (alignment == m_vAlign)
        return;
    m_vAlign = alignment;
    position();
    emit verticalAlignmentChanged();
}

void KeelPagedView::setWrapMode(WrapMode mode)
{
    if (mode == m_wrapMode)
        return;
    m_wrapMode = mode;
    emit wrapModeChanged();
    layout();
}

void KeelPagedView::setHorizontalSpacing(qreal spacing)
{
    if (qFuzzyCompare(spacing, m_hSpacing))
        return;
    m_hSpacing = spacing;
    position();
    updateAttached();
    emit horizontalSpacingChanged();
}

void KeelPagedView::setVerticalSpacing(qreal spacing)
{
    if (qFuzzyCompare(spacing, m_vSpacing))
        return;
    m_vSpacing = spacing;
    position();
    updateAttached();
    emit verticalSpacingChanged();
}

// Writing currentIndex moves there as moveTo() does, animated.
void KeelPagedView::setCurrentIndex(int index)
{
    if (!m_complete || index < 0 || index >= m_count || m_shownIndex < 0 || m_shownIndex >= m_count) {
        if (index == m_currentIndex)
            return;
        m_currentIndex = index;
        m_shownIndex = index;
        emit currentIndexChanged();
        layout();
        return;
    }
    if (index != m_currentIndex)
        animateTo(index, index > m_currentIndex ? 1 : -1);
}

void KeelPagedView::setInteractive(bool interactive)
{
    if (interactive == m_interactive)
        return;
    m_interactive = interactive;
    updateHandler();
    emit interactiveChanged();
}

void KeelPagedView::setDragThreshold(int threshold)
{
    if (threshold == m_dragThreshold)
        return;
    m_dragThreshold = threshold;
    updateHandler();
    emit dragThresholdChanged();
}

void KeelPagedView::setMoveDragThreshold(int threshold)
{
    if (threshold == m_moveDragThreshold)
        return;
    m_moveDragThreshold = threshold;
    emit moveDragThresholdChanged();
}

void KeelPagedView::setMoveDuration(int duration)
{
    if (duration == m_moveDuration)
        return;
    m_moveDuration = duration;
    m_animation->setDuration(qMax(0, duration));
    emit moveDurationChanged();
}

void KeelPagedView::setCacheSize(int size)
{
    if (size == m_cacheSize)
        return;
    m_cacheSize = size;
    emit cacheSizeChanged();
    layout();
}

void KeelPagedView::updateHandler()
{
    m_handler->setEnabled(m_interactive && m_count > 0);
    m_handler->xAxis()->setEnabled(horizontal());
    m_handler->yAxis()->setEnabled(!horizontal());
    if (m_dragThreshold > 0)
        m_handler->setDragThreshold(m_dragThreshold);
}

// ---------------------------------------------------------------------------
// moveTo() and itemAt()
// ---------------------------------------------------------------------------

// Out of range: nothing. Else the way of the sign of (index - currentIndex);
// moveTo(index) is moveTo(index, Animated).
void KeelPagedView::moveTo(int index, Transition transition)
{
    if (index < 0 || index >= m_count)
        return;
    if (transition == Immediate) {
        m_animation->stop();
        m_transitionFrom = -1;
        m_alternateIndex = -1;
        setOffset(0);
        setCurrent(index);
        layout();
    } else if (index != m_currentIndex) {
        animateTo(index, index > m_currentIndex ? 1 : -1);
    }
}

// The current or the alternate page (the one a drag or a move slides in or
// out, none at rest), else null (even for a cached page); nothing is made.
QQuickItem *KeelPagedView::itemAt(int index) const
{
    if (index < 0 || (index != m_currentIndex && index != m_alternateIndex))
        return nullptr;
    for (const Page &page : m_window) {
        if (page.index == index)
            return page.item;
    }
    return nullptr;
}

// ---------------------------------------------------------------------------
// Wrapping and the page window
// ---------------------------------------------------------------------------

qreal KeelPagedView::extent() const
{
    return horizontal() ? m_content->width() + m_hSpacing : m_content->height() + m_vSpacing;
}

// The page before `index`: WrapBegin and Wrap wrap at the begin, with more
// than one page.
int KeelPagedView::prev(int index) const
{
    if (index > 0)
        return index - 1;
    return (m_wrapMode == Wrap || m_wrapMode == WrapBegin) && m_count > 1 ? m_count - 1 : -1;
}

// The page after `index`: WrapEnd and Wrap wrap at the end.
int KeelPagedView::next(int index) const
{
    if (index < m_count - 1)
        return index + 1;
    return (m_wrapMode == Wrap || m_wrapMode == WrapEnd) && m_count > 1 ? 0 : -1;
}

// The page an offset pulls in, or -1.
int KeelPagedView::revealing(qreal offset) const
{
    const qreal d = offset * sign();
    return d > 0 ? prev(m_currentIndex) : d < 0 ? next(m_currentIndex) : -1;
}

// The pages to keep: index -> position from the current one.
QMap<int, int> KeelPagedView::wanted() const
{
    QMap<int, int> wanted;
    if (m_count == 0 || m_currentIndex < 0 || m_currentIndex >= m_count)
        return wanted;
    wanted.insert(m_currentIndex, 0);
    // Made ahead: only the page after the current one (phone-values.adoc,
    // probe pagedview: the current page and its neighbour, the next one
    // after a move). The other pages of the cache window are kept once
    // made (by a drag or a move), not made ahead. An ObjectModel's items
    // all exist already (the app's): the whole window lies beside the
    // current one, as before.
    const int radius = qMax(0, (m_cacheSize - 1) / 2);
    int p = m_currentIndex;
    int n = m_currentIndex;
    for (int k = 1; k <= radius; ++k) {
        p = p >= 0 ? prev(p) : -1;
        n = n >= 0 ? next(n) : -1;
        if (n >= 0 && !wanted.contains(n) && (k == 1 || m_objectModel || m_held.contains(n)))
            wanted.insert(n, k);
        if (p >= 0 && !wanted.contains(p) && (m_objectModel || m_held.contains(p)))
            wanted.insert(p, -k);
    }
    // The neighbour a drag is pulling in.
    const int pulled = revealing(m_offset);
    if (pulled >= 0 && !wanted.contains(pulled))
        wanted.insert(pulled, m_offset * sign() > 0 ? -1 : 1);
    if (m_transitionFrom >= 0 && m_transitionFrom < m_count && m_transitionFrom != m_currentIndex)
        wanted.insert(m_transitionFrom, m_transitionR);
    return wanted;
}

void KeelPagedView::updateCount()
{
    const int c = m_model ? m_model->count() : 0;
    if (c == m_count)
        return;
    m_count = c;
    updateHandler();
    emit countChanged();
    if (!m_complete)
        return;
    if (m_count > 0 && (m_currentIndex < 0 || m_currentIndex >= m_count))
        setCurrent(qBound(0, m_currentIndex, m_count - 1));
    layout();
}

// The held pages' indexes after the model changed; a page whose row is gone
// is put out of sight and released later.
void KeelPagedView::remapHeld()
{
    if (!m_model)
        return;
    QHash<int, QPointer<QQuickItem>> held;
    for (auto it = m_held.cbegin(); it != m_held.cend(); ++it) {
        QQuickItem *item = it.value();
        if (!item)
            continue;
        const int index = m_model->indexOf(item, nullptr);
        if (index >= 0 && !held.contains(index)) {
            held.insert(index, item);
        } else {
            if (!m_objectModel)
                item->setVisible(false);
            m_removed.append(item);
            scheduleRelease();
        }
    }
    m_held = held;
}

QQuickItem *KeelPagedView::acquire(int index)
{
    if (QQuickItem *item = m_held.value(index))
        return item;
    QObject *object = m_model->object(index, QQmlIncubator::AsynchronousIfNested);
    if (!object)
        return nullptr; // made later: createdItem lays out again
    auto *item = qobject_cast<QQuickItem *>(object);
    if (!item) {
        qmlWarning(this) << "PagedView: a page must be an Item";
        m_model->release(object);
        return nullptr;
    }
    hold(index, item);
    return item;
}

void KeelPagedView::hold(int index, QQuickItem *item)
{
    m_held.insert(index, item);
    item->setParentItem(m_content);
    if (auto *attached = qobject_cast<KeelPagedViewAttached *>(qmlAttachedPropertiesObject<KeelPagedView>(item, true)))
        attached->setView(this);
    // Alignment follows the page's size.
    connect(item, &QQuickItem::widthChanged, this, &KeelPagedView::position, Qt::UniqueConnection);
    connect(item, &QQuickItem::heightChanged, this, &KeelPagedView::position, Qt::UniqueConnection);
}

void KeelPagedView::releaseItem(QQuickItem *item)
{
    if (!item || !m_model)
        return;
    disconnect(item, nullptr, this, nullptr);
    if (auto *attached = qobject_cast<KeelPagedViewAttached *>(qmlAttachedPropertiesObject<KeelPagedView>(item, false)))
        attached->setState(false, false);
    if (!m_objectModel) {
        item->setVisible(false);
        QQuickItemPrivate::get(item)->setCulled(false);
    }
    m_model->release(item);
}

// Pages are released after the model is done changing: releasing from inside
// its own change signals re-enters the DelegateModel.
void KeelPagedView::scheduleRelease()
{
    if (m_releaseScheduled)
        return;
    m_releaseScheduled = true;
    QMetaObject::invokeMethod(this, &KeelPagedView::releasePages, Qt::QueuedConnection);
}

void KeelPagedView::releasePages()
{
    m_releaseScheduled = false;
    if (!m_model)
        return;
    const QList<QPointer<QQuickItem>> removed = m_removed;
    m_removed.clear();
    for (const QPointer<QQuickItem> &item : removed)
        releaseItem(item);
    if (m_objectModel)
        return;
    remapHeld();
    const QMap<int, int> keep = wanted();
    for (auto it = m_held.begin(); it != m_held.end();) {
        if (keep.contains(it.key())) {
            ++it;
            continue;
        }
        QPointer<QQuickItem> item = it.value();
        it = m_held.erase(it);
        releaseItem(item);
    }
}

void KeelPagedView::layout()
{
    if (!m_complete || !m_model)
        return;
    if (m_inLayout) {
        m_layoutAgain = true;
        return;
    }
    m_inLayout = true;
    do {
        m_layoutAgain = false;
        if (m_model->count() != m_count)
            updateCount(); // a change the count signal has not told yet
        remapHeld();
        const QMap<int, int> want = wanted();
        if (m_objectModel) {
            layoutObjects(want);
            continue;
        }
        scheduleRelease();
        QList<Page> pages;
        QQuickItem *current = nullptr;
        for (auto it = want.cbegin(); it != want.cend(); ++it) {
            QQuickItem *item = acquire(it.key());
            if (!item)
                continue;
            pages.append({item, it.key(), it.value()});
            if (it.key() == m_currentIndex)
                current = item;
        }
        // A page that left the window stays made until releasePages():
        // out of sight meanwhile.
        for (const Page &old : std::as_const(m_window)) {
            bool kept = false;
            for (const Page &page : std::as_const(pages))
                kept = kept || page.item == old.item;
            if (!kept && old.item)
                old.item->setVisible(false);
        }
        m_window = pages;
        position();
        // The attached properties first: a currentItem handler reads
        // PagedView.isCurrentItem (jolla-camera's switcher does).
        updateAttached();
        setCurrentItem(current);
    } while (m_layoutAgain);
    m_inLayout = false;
}

// An ObjectModel's items all stay laid out: the wanted ones where wanted()
// puts them, the others in index order beyond them, out of view.
void KeelPagedView::layoutObjects(const QMap<int, int> &want)
{
    QList<Page> pages;
    QQuickItem *current = nullptr;
    for (int index = 0; index < m_count; ++index) {
        QQuickItem *item = acquire(index);
        if (!item)
            continue;
        const int r = want.contains(index) ? want.value(index) : (index - m_currentIndex) * 2 * qMax(1, m_cacheSize);
        pages.append({item, index, r});
        if (index == m_currentIndex)
            current = item;
    }
    m_window = pages;
    position();
    updateAttached();
    setCurrentItem(current);
}

void KeelPagedView::position()
{
    for (const Page &page : std::as_const(m_window))
        positionPage(page);
}

void KeelPagedView::positionPage(const Page &page)
{
    QQuickItem *item = page.item;
    if (!item)
        return;
    const qreal cw = m_content->width();
    const qreal ch = m_content->height();
    const qreal ax = m_hAlign == AlignLeft ? 0 : m_hAlign == AlignRight ? cw - item->width() : (cw - item->width()) / 2;
    const qreal ay = m_vAlign == AlignTop ? 0 : m_vAlign == AlignBottom ? ch - item->height() : (ch - item->height()) / 2;
    qreal along = axis(page.r);
    // An ObjectModel's items are the app's: their own `visible` stays, and
    // they lie beside the current one.
    if (m_objectModel) {
        item->setPosition(horizontal() ? QPointF(along + ax, ay) : QPointF(ax, along + ay));
        return;
    }
    // A page out of sight rests where the current page does, visible but
    // not exposed (phone-values.adoc, probe pagedview), and not drawn. The
    // current and the alternate page keep their offsets: at the start of a
    // move the new current page lies one whole page away, out of sight, and
    // slides in from there.
    const bool shown = qAbs(along) < extent();
    if (!shown && page.index != m_currentIndex && page.index != m_alternateIndex)
        along = 0;
    item->setPosition(horizontal() ? QPointF(along + ax, ay) : QPointF(ax, along + ay));
    item->setVisible(true);
    QQuickItemPrivate::get(item)->setCulled(!shown);
}

void KeelPagedView::updateAttached()
{
    QList<QObject *> exposed;
    for (const Page &page : std::as_const(m_window)) {
        if (!page.item)
            continue;
        const bool shown = qAbs(axis(page.r)) < extent();
        if (auto *attached = qobject_cast<KeelPagedViewAttached *>(
                    qmlAttachedPropertiesObject<KeelPagedView>(page.item, true))) {
            attached->setView(this);
            attached->setState(page.index == m_currentIndex, shown);
        }
        if (shown)
            exposed.append(page.item);
    }
    if (exposed != m_exposedItems) {
        m_exposedItems = exposed;
        emit exposedItemsChanged();
    }
}

void KeelPagedView::setCurrent(int index)
{
    m_shownIndex = index;
    if (index == m_currentIndex)
        return;
    m_currentIndex = index;
    emit currentIndexChanged();
}

void KeelPagedView::setCurrentItem(QQuickItem *item)
{
    if (item == m_currentItem)
        return;
    m_currentItem = item;
    readEffectiveDirection();
    emit currentItemChanged();
}

void KeelPagedView::setOffset(qreal offset)
{
    // At rest there is no alternate page: itemAt() gives the current page
    // only (phone-values.adoc, probe pagedview). Cleared before the pages
    // and exposedItems change, so a binding on them (TabButton's
    // itemAt(tabIndex)) sees it.
    if (offset == 0)
        m_alternateIndex = -1;
    if (offset == m_offset)
        return;
    m_offset = offset;
    position();
    updateAttached();
    emit distanceChanged();
}

// ---------------------------------------------------------------------------
// Moves
// ---------------------------------------------------------------------------

void KeelPagedView::animateTo(int index, int dir)
{
    m_animation->stop();
    const int from = m_currentIndex;
    m_alternateIndex = from;
    setCurrent(index);
    // The new page continues from where it was; the old one leaves.
    const qreal start = m_offset;
    const int before = sign();
    m_offset += dir * sign() * extent();
    m_transitionFrom = from;
    m_transitionR = -dir;
    layout();
    // The new current page brought another direction: the old page stays
    // where it is, the new one comes from that direction's side.
    if (sign() != before) {
        m_offset = start + dir * sign() * extent();
        position();
        updateAttached();
    }
    emit distanceChanged();
    startSpring();
}

// The pages slide to rest (offset 0).
void KeelPagedView::startSpring()
{
    m_animation->stop();
    m_animation->setStartValue(m_offset);
    m_animation->setEndValue(qreal(0));
    m_animation->start();
    updateMoving();
}

void KeelPagedView::finishTransition()
{
    if (m_transitionFrom < 0 && m_offset == 0)
        return;
    m_transitionFrom = -1;
    layout();
}

void KeelPagedView::updateMoving()
{
    const bool dragging = m_handler->active() || m_chained;
    const bool moving = dragging || m_animation->state() == QAbstractAnimation::Running;
    const bool draggingChange = dragging != m_dragging;
    const bool movingChange = moving != m_moving;
    m_dragging = dragging;
    m_moving = moving;
    if (draggingChange)
        emit draggingChanged();
    if (movingChange)
        emit movingChanged();
}

// ---------------------------------------------------------------------------
// The drag
// ---------------------------------------------------------------------------

void KeelPagedView::dragActiveChanged()
{
    if (m_handler->active()) {
        m_animation->stop();
        m_dragBase = m_offset;
        updateMoving();
        return;
    }
    const QVector2D v = m_handler->centroid().velocity();
    const qreal velocity = horizontal() ? v.x() : v.y();
    if (KeelPagedView *chain = m_dragChain) {
        m_dragChain = nullptr;
        chain->endChain(velocity);
    } else {
        release(velocity);
    }
    updateMoving();
}

void KeelPagedView::dragTranslationChanged()
{
    if (!m_handler->active())
        return;
    const QVector2D translation = m_handler->activeTranslation();
    const qreal t = horizontal() ? translation.x() : translation.y();
    if (!m_dragChain && m_dragBase == 0 && m_offset == 0 && t != 0 && revealing(t) < 0) {
        if (KeelPagedView *outer = chainTarget(t)) {
            m_dragChain = outer;
            outer->beginChain();
        }
    }
    if (m_dragChain)
        m_dragChain->drag(t);
    else
        drag(t);
}

void KeelPagedView::drag(qreal translation)
{
    qreal offset = m_dragBase + translation;
    const int pulled = revealing(offset);
    if (offset != 0 && pulled < 0) {
        // No page there: resist, as far as a third of the view.
        const qreal third = extent() / 3;
        offset = qBound(-third, offset / 3, third);
    }
    if (offset != 0 && pulled >= 0)
        m_alternateIndex = pulled;
    const qreal before = m_offset * sign();
    const qreal after = offset * sign();
    setOffset(offset);
    if ((before > 0) != (after > 0) || (before < 0) != (after < 0))
        layout();
}

void KeelPagedView::release(qreal velocity)
{
    const qreal d = m_offset * sign();
    const qreal v = velocity * sign();
    if ((d > m_moveDragThreshold || (v > flickVelocity && d > 0)) && prev(m_currentIndex) >= 0)
        animateTo(prev(m_currentIndex), -1);
    else if ((d < -m_moveDragThreshold || (v < -flickVelocity && d < 0)) && next(m_currentIndex) >= 0)
        animateTo(next(m_currentIndex), 1);
    else
        startSpring();
}

bool KeelPagedView::takesChain(qreal offset) const
{
    return m_interactive && m_count > 0 && !m_handler->active() && revealing(offset) >= 0;
}

// The nearest enclosing PagedView on the same axis with a page there.
KeelPagedView *KeelPagedView::chainTarget(qreal offset) const
{
    for (QQuickItem *p = parentItem(); p; p = p->parentItem()) {
        auto *view = qobject_cast<KeelPagedView *>(p);
        if (view && view->horizontal() == horizontal() && view->takesChain(offset))
            return view;
    }
    return nullptr;
}

void KeelPagedView::beginChain()
{
    m_animation->stop();
    m_dragBase = m_offset;
    m_chained = true;
    updateMoving();
}

void KeelPagedView::endChain(qreal velocity)
{
    m_chained = false;
    release(velocity);
    updateMoving();
}

// ---------------------------------------------------------------------------
// The attached object
// ---------------------------------------------------------------------------

KeelPagedViewAttached::KeelPagedViewAttached(QObject *attachee)
    : QObject(attachee)
    , m_item(qobject_cast<QQuickItem *>(attachee))
{
    if (m_item) {
        connect(m_item, &QQuickItem::parentChanged, this, &KeelPagedViewAttached::findView);
        findView();
    }
}

qreal KeelPagedViewAttached::contentWidth() const
{
    return m_view ? m_view->contentItem()->width() : 0;
}

qreal KeelPagedViewAttached::contentHeight() const
{
    return m_view ? m_view->contentItem()->height() : 0;
}

KeelPagedView::Direction KeelPagedViewAttached::direction() const
{
    if (m_directionSet)
        return m_direction;
    return m_view ? m_view->direction() : KeelPagedView::LeftToRight;
}

void KeelPagedViewAttached::setDirection(KeelPagedView::Direction direction)
{
    const KeelPagedView::Direction old = this->direction();
    disconnect(m_directionConnection);
    m_directionSet = true;
    m_direction = direction;
    if (direction != old)
        emit directionChanged();
}

// An item that is not (yet) a page: the view among its ancestors.
void KeelPagedViewAttached::findView()
{
    if (m_explicit)
        return;
    KeelPagedView *found = nullptr;
    for (QQuickItem *p = m_item ? m_item->parentItem() : nullptr; p && !found; p = p->parentItem())
        found = qobject_cast<KeelPagedView *>(p);
    if (found != m_view)
        watchView(found);
}

// The view sets its pages' attached objects.
void KeelPagedViewAttached::setView(KeelPagedView *view)
{
    m_explicit = true;
    if (view != m_view)
        watchView(view);
}

void KeelPagedViewAttached::watchView(KeelPagedView *view)
{
    const qreal width = contentWidth();
    const qreal height = contentHeight();
    const KeelPagedView::Direction direction = this->direction();
    if (m_view) {
        disconnect(m_view, nullptr, this, nullptr);
        disconnect(m_view->contentItem(), nullptr, this, nullptr);
    }
    m_view = view;
    if (m_view) {
        connect(m_view->contentItem(), &QQuickItem::widthChanged, this, &KeelPagedViewAttached::contentWidthChanged);
        connect(m_view->contentItem(), &QQuickItem::heightChanged, this, &KeelPagedViewAttached::contentHeightChanged);
        if (!m_directionSet)
            m_directionConnection = connect(m_view, &KeelPagedView::directionChanged, this,
                                            &KeelPagedViewAttached::directionChanged);
    }
    emit viewChanged();
    if (width != contentWidth())
        emit contentWidthChanged();
    if (height != contentHeight())
        emit contentHeightChanged();
    if (direction != this->direction())
        emit directionChanged();
}

void KeelPagedViewAttached::setState(bool current, bool exposed)
{
    if (current != m_current) {
        m_current = current;
        emit currentItemChanged();
    }
    if (exposed != m_exposed) {
        m_exposed = exposed;
        emit exposedChanged();
    }
}
