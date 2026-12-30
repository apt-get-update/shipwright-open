// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see autoscroll.h.

#include "autoscroll.h"

#include <QDebug>
#include <QQmlComponent>
#include <QQmlEngine>

// Qt::Horizontal's flickableDirection (Flickable.HorizontalFlick), and
// Qt::Vertical's: a flickable with exactly the other one is passed over.
static const int horizontalFlick = 1;
static const int verticalFlick = 2;

// The window makes the page shorter in steps while the keyboard slides in, a
// step a frame: one scroll, once the view has kept its size this long (ms).
static const int viewSettleTime = 50;

KeelAutoScrollAttached *KeelAutoScrollAttached::attach(QObject *attachee, Qt::Orientation orientation)
{
    auto *item = qobject_cast<QQuickItem *>(attachee);
    if (!item) {
        qWarning() << "Attachee is not a QQuickItem" << attachee;
        return nullptr;
    }
    return new KeelAutoScrollAttached(item, orientation);
}

KeelAutoScrollAttached::KeelAutoScrollAttached(QQuickItem *item, Qt::Orientation orientation)
    : QObject(item)
    , m_item(item)
    , m_orientation(orientation)
    , m_empty(item->width() <= 0 || item->height() <= 0)
{
    connect(item, &QQuickItem::widthChanged, this, &KeelAutoScrollAttached::itemResized);
    connect(item, &QQuickItem::heightChanged, this, &KeelAutoScrollAttached::itemResized);
    connect(item, &QQuickItem::visibleChanged, this, &KeelAutoScrollAttached::update);
    connect(item, &QQuickItem::windowChanged, this, &KeelAutoScrollAttached::update);
    connect(item, &QQuickItem::parentChanged, this, &KeelAutoScrollAttached::update);
}

KeelAutoScrollAttached::~KeelAutoScrollAttached()
{
    if (m_controller)
        m_controller->leave(this);
}

void KeelAutoScrollAttached::setKeepVisible(bool keep)
{
    if (keep == m_keepVisible)
        return;
    m_keepVisible = keep;
    m_followItem = keep;
    emit keepVisibleChanged();
    // Already there for the cursor: the item now counts too.
    if (!update() && keep)
        schedule(m_animated);
}

void KeelAutoScrollAttached::setCursorRectangle(const QRectF &rect)
{
    const bool changed = rect != m_rect;
    const bool had = m_hasCursor;
    if (had && !changed)
        return;
    m_rect = rect;
    m_hasCursor = true;
    m_followCursor = true;
    if (changed)
        emit cursorRectangleChanged();
    if (!had)
        emit hasCursorChanged();
    if (!update())
        schedule(false);
}

void KeelAutoScrollAttached::resetCursorRectangle()
{
    if (!m_hasCursor)
        return;
    const bool changed = m_rect != QRectF();
    m_rect = QRectF();
    m_hasCursor = false;
    m_followCursor = false;
    if (changed)
        emit cursorRectangleChanged();
    emit hasCursorChanged();
    update();
}

void KeelAutoScrollAttached::setModal(bool m)
{
    if (m == m_modal)
        return;
    m_modal = m;
    emit modalChanged();
    if (m_controller)
        m_controller->refresh();
}

QQuickItem *KeelAutoScrollAttached::findFlickable() const
{
    const int otherWay = m_orientation == Qt::Vertical ? horizontalFlick : verticalFlick;
    for (QQuickItem *p = m_item->parentItem(); p; p = p->parentItem()) {
        if (p->inherits("QQuickFlickable") && p->property("flickableDirection").toInt() != otherWay
            && p->metaObject()->indexOfProperty("__silica_hidden_flickable") < 0)
            return p;
    }
    return nullptr;
}

bool KeelAutoScrollAttached::update()
{
    if (!m_item)
        return false;
    const bool works = (m_keepVisible || m_hasCursor) && m_item->isVisible() && m_item->window();
    QQuickItem *flickable = works ? findFlickable() : nullptr;
    if (flickable ? m_controller && m_controller->flickable() == flickable : !m_controller)
        return false;
    if (m_controller)
        m_controller->leave(this);
    m_controller = flickable ? KeelAutoScrollController::of(flickable, qmlEngine(m_item)) : nullptr;
    if (m_controller) {
        m_followItem = m_keepVisible;
        m_controller->join(this);
    }
    return true;
}

void KeelAutoScrollAttached::itemResized()
{
    const bool empty = m_item->width() <= 0 || m_item->height() <= 0;
    if (m_empty && !empty)
        m_followItem = m_keepVisible;
    m_empty = empty;
    schedule(false);
}

void KeelAutoScrollAttached::schedule(bool animated)
{
    if (m_controller)
        m_controller->schedule(m_orientation, animated);
}

qreal KeelAutoScrollAttached::place(QQuickItem *content, qreal viewSize, qreal position, qreal rest) const
{
    const bool vertical = m_orientation == Qt::Vertical;
    const qreal lead = vertical ? m_margins[0] : m_margins[2];
    const qreal trail = vertical ? m_margins[1] : m_margins[3];

    // The view shows `rect` whole from `last` to `first`.
    qreal first = 0;
    qreal last = 0;
    const auto measure = [&](const QRectF &rect) {
        const QRectF r = m_item->mapRectToItem(content, rect);
        first = (vertical ? r.top() : r.left()) - lead;
        last = (vertical ? r.bottom() : r.right()) + trail - viewSize;
    };

    if (m_hasCursor && m_followCursor) {
        measure(m_rect);
        if (position > first && position >= last)
            position = first;
        else if (position < last && position <= first)
            position = last;
    }
    if (m_keepVisible && m_followItem) {
        measure(QRectF(0, 0, m_item->width(), m_item->height()));
        // Larger than the view, it comes in by its nearest edge.
        if (position > first && position >= last)
            position = qMax(first, last);
        else if (position < last && position <= first)
            position = qMin(first, last);
        else if (m_restore && last <= position && position <= first && position > rest)
            position = qMax(last, rest);
    }
    return position;
}

KeelAutoScrollController::KeelAutoScrollController(QObject *parent)
    : QObject(parent)
{
    for (Qt::Orientation o : { Qt::Horizontal, Qt::Vertical }) {
        QTimer &settled = axis(o).viewSettled;
        settled.setSingleShot(true);
        settled.setInterval(viewSettleTime);
        connect(&settled, &QTimer::timeout, this, [this, o] { schedule(o, false); });
    }
}

KeelAutoScrollController *KeelAutoScrollController::of(QQuickItem *flickable, QQmlEngine *engine)
{
    const auto controllers = flickable->findChildren<KeelAutoScrollController *>(QString(), Qt::FindDirectChildrenOnly);
    for (KeelAutoScrollController *controller : controllers) {
        if (controller->m_flickable == flickable)
            return controller;
    }
    if (!engine)
        return nullptr;

    QQmlComponent component(engine, QUrl(QStringLiteral("qrc:/qt/qml/Sailfish/Silica/private/AutoScrollController.qml")));
    QObject *object = component.beginCreate(engine->rootContext());
    auto *controller = qobject_cast<KeelAutoScrollController *>(object);
    if (controller) {
        // Before its bindings are read.
        controller->setParent(flickable);
        controller->setFlickable(flickable);
        QQmlEngine::setObjectOwnership(controller, QQmlEngine::CppOwnership);
    } else {
        qWarning() << "VerticalAutoScroll, HorizontalAutoScroll: no controller" << component.errors();
    }
    if (object)
        component.completeCreate();
    if (!controller)
        delete object;
    return controller;
}

void KeelAutoScrollController::setFlickable(QQuickItem *flickable)
{
    m_flickable = flickable;
    connect(flickable, &QQuickItem::widthChanged, this, [this] { viewResized(Qt::Horizontal); });
    connect(flickable, &QQuickItem::heightChanged, this, [this] { viewResized(Qt::Vertical); });
    connect(flickable, SIGNAL(movementStarted()), this, SLOT(movementStarted()));
    connect(flickable, SIGNAL(movementEnded()), this, SLOT(movementEnded()));
}

qreal KeelAutoScrollController::position(Qt::Orientation orientation) const
{
    return m_flickable ? m_flickable->property(orientation == Qt::Vertical ? "contentY" : "contentX").toReal() : 0;
}

void KeelAutoScrollController::join(KeelAutoScrollAttached *scroll)
{
    const Qt::Orientation o = scroll->orientation();
    Axis &a = axis(o);
    if (a.scrolls.isEmpty())
        a.rest = position(o);
    a.scrolls.append(scroll);
    // The first to join is followed until it leaves; one that joins inside
    // another brings that one to the front.
    KeelAutoScrollAttached *outermost = around(scroll).constLast();
    if (outermost != scroll)
        a.scrolls.move(a.scrolls.indexOf(outermost), 0);
    refresh();
    schedule(o, scroll->animated());
}

void KeelAutoScrollController::leave(KeelAutoScrollAttached *scroll)
{
    axis(scroll->orientation()).scrolls.removeOne(scroll);
    refresh();
}

QList<KeelAutoScrollAttached *> KeelAutoScrollController::around(KeelAutoScrollAttached *scroll)
{
    QList<KeelAutoScrollAttached *> found { scroll };
    const QList<KeelAutoScrollAttached *> &scrolls = axis(scroll->orientation()).scrolls;
    for (QQuickItem *p = scroll->item() ? scroll->item()->parentItem() : nullptr; p && p != m_flickable; p = p->parentItem()) {
        for (KeelAutoScrollAttached *s : scrolls) {
            if (s->item() == p)
                found.append(s);
        }
    }
    return found;
}

QList<KeelAutoScrollAttached *> KeelAutoScrollController::chain(Qt::Orientation orientation)
{
    const QList<KeelAutoScrollAttached *> scrolls = axis(orientation).scrolls;
    if (scrolls.isEmpty())
        return {};
    // The deepest nesting under the followed one.
    const QList<KeelAutoScrollAttached *> first = around(scrolls.constFirst());
    QList<KeelAutoScrollAttached *> longest = first;
    for (KeelAutoScrollAttached *s : scrolls) {
        const QList<KeelAutoScrollAttached *> candidate = around(s);
        if (candidate.constLast() == first.constLast() && candidate.size() > longest.size())
            longest = candidate;
    }
    return longest;
}

void KeelAutoScrollController::refresh()
{
    bool modal = false;
    bool changed[2] = {};
    for (Qt::Orientation o : { Qt::Horizontal, Qt::Vertical }) {
        const QList<KeelAutoScrollAttached *> followed = chain(o);
        for (KeelAutoScrollAttached *s : followed)
            modal = modal || s->modal();
        QQuickItem *item = followed.isEmpty() ? nullptr : followed.constLast()->item();
        changed[o == Qt::Vertical ? 1 : 0] = item != axis(o).followed;
        axis(o).followed = item;
    }
    const bool active = m_axes[0].followed || m_axes[1].followed;
    const bool activeDiffers = active != m_active;
    const bool modalDiffers = modal != m_modal;
    m_active = active;
    m_modal = modal;
    if (changed[0])
        emit horizontalScrollItemChanged();
    if (changed[1])
        emit verticalScrollItemChanged();
    if (activeDiffers)
        emit activeChanged();
    if (modalDiffers)
        emit modalChanged();
}

void KeelAutoScrollController::viewResized(Qt::Orientation orientation)
{
    Axis &a = axis(orientation);
    if (!a.scrolls.isEmpty())
        a.viewSettled.start();
}

void KeelAutoScrollController::movementStarted()
{
    for (const Axis &a : m_axes) {
        for (KeelAutoScrollAttached *s : a.scrolls)
            s->stopFollowing();
    }
}

void KeelAutoScrollController::movementEnded()
{
    for (Qt::Orientation o : { Qt::Horizontal, Qt::Vertical })
        axis(o).rest = position(o);
}

void KeelAutoScrollController::schedule(Qt::Orientation orientation, bool animated)
{
    Axis &a = axis(orientation);
    a.animated = a.animated || animated;
    if (a.pending)
        return;
    a.pending = true;
    QMetaObject::invokeMethod(this, [this, orientation] { scrollNow(orientation); }, Qt::QueuedConnection);
}

void KeelAutoScrollController::scrollNow(Qt::Orientation orientation)
{
    Axis &a = axis(orientation);
    const bool animated = a.animated;
    a.pending = false;
    a.animated = false;
    if (!m_flickable || a.scrolls.isEmpty())
        return;

    const bool vertical = orientation == Qt::Vertical;
    auto *content = m_flickable->property("contentItem").value<QQuickItem *>();
    const qreal viewSize = vertical ? m_flickable->height() : m_flickable->width();
    const qreal now = position(orientation);
    qreal to = now;
    const QList<KeelAutoScrollAttached *> followed = chain(orientation);
    for (KeelAutoScrollAttached *s : followed)
        to = s->place(content, viewSize, to, a.rest);

    // Writing the position, even the same one, would end a movement by hand.
    if (to == now && m_flickable->property("moving").toBool())
        return;
    if (vertical)
        emit scrollVertically(to, animated);
    else
        emit scrollHorizontally(to, animated);
}
