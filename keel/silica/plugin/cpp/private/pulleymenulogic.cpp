// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see pulleymenulogic.h.

#include "pulleymenulogic.h"
#include "keeltheme.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QStyleHints>
#include <QTouchEvent>
#include <QtMath>

KeelPulleyMenuLogic::KeelPulleyMenuLogic(QObject *parent)
    : QObject(parent)
{
}

KeelPulleyMenuLogic::~KeelPulleyMenuLogic()
{
    if (m_window)
        m_window->removeEventFilter(this);
}

void KeelPulleyMenuLogic::setFlickable(QQuickItem *flickable)
{
    if (flickable == m_flickable)
        return;
    for (const auto &c : std::as_const(m_connections))
        disconnect(c);
    m_connections.clear();
    m_flickable = flickable;
    lookUpProperties();
    if (flickable) {
        // As in Silica: contentY, dragging, verticalVelocity and flickEnded;
        // not moving.
        m_connections << connect(flickable, SIGNAL(contentYChanged()), this, SLOT(update()));
        m_connections << connect(flickable, SIGNAL(draggingChanged()), this, SLOT(draggingChanged()));
        if (flickable->metaObject()->indexOfSignal("verticalVelocityChanged()") >= 0)
            m_connections << connect(flickable, SIGNAL(verticalVelocityChanged()), this, SLOT(velocityChanged()));
        if (flickable->metaObject()->indexOfSignal("flickEnded()") >= 0)
            m_connections << connect(flickable, SIGNAL(flickEnded()), this, SLOT(flickEnded()));
        m_connections << connect(flickable, &QQuickItem::windowChanged, this, &KeelPulleyMenuLogic::watchWindow);
    }
    watchWindow();
    if (menu() && menu()->metaObject()->indexOfSignal("_inactivePositionChanged()") >= 0) {
        m_connections << connect(menu(), SIGNAL(_inactivePositionChanged()), this, SLOT(inactivePositionChanged()));
        m_rest = menuReal(InactivePosition);
    }
    emit flickableChanged();
    update();
}

void KeelPulleyMenuLogic::lookUpProperties() const
{
    static const char *const viewNames[ViewPropertyCount] = {
        "contentY", "dragging", "moving", "flickingVertically", "contentHeight", "originY",
        "pullDownMenu", "pushUpMenu", "verticalVelocity", "flickDeceleration",
    };
    static const char *const menuNames[MenuPropertyCount] = {
        "active", "_inactivePosition", "_finalPosition", "_maxDragPosition", "_activationPermitted",
        "_activationInhibited", "_snapThreshold", "_snapCalculationVelocity",
        "enabled", "visible", "_contentColumn", "_changingListView",
    };
    m_viewMeta = m_flickable ? m_flickable->metaObject() : nullptr;
    for (int i = 0; i < ViewPropertyCount; ++i)
        m_view[i] = m_viewMeta ? m_viewMeta->property(m_viewMeta->indexOfProperty(viewNames[i])) : QMetaProperty();
    m_menuMeta = menu() ? menu()->metaObject() : nullptr;
    for (int i = 0; i < MenuPropertyCount; ++i)
        m_menu[i] = m_menuMeta ? m_menuMeta->property(m_menuMeta->indexOfProperty(menuNames[i])) : QMetaProperty();
}

QVariant KeelPulleyMenuLogic::view(ViewProperty p) const
{
    if (!m_flickable)
        return QVariant();
    if (m_flickable->metaObject() != m_viewMeta)
        lookUpProperties();
    return m_view[p].isValid() ? m_view[p].read(m_flickable) : QVariant();
}

QVariant KeelPulleyMenuLogic::menuValue(MenuProperty p) const
{
    QObject *m = menu();
    if (!m)
        return QVariant();
    if (m->metaObject() != m_menuMeta)
        lookUpProperties();
    return m_menu[p].isValid() ? m_menu[p].read(m) : QVariant();
}

void KeelPulleyMenuLogic::setMenuValue(MenuProperty p, const QVariant &value)
{
    QObject *m = menu();
    if (!m)
        return;
    if (m->metaObject() != m_menuMeta)
        lookUpProperties();
    if (m_menu[p].isValid())
        m_menu[p].write(m, value);
}

void KeelPulleyMenuLogic::setPullDownType(bool pullDown)
{
    if (pullDown == m_pullDown)
        return;
    m_pullDown = pullDown;
    emit pullDownTypeChanged();
    update();
}

qreal KeelPulleyMenuLogic::contentY() const
{
    return view(ContentY).toReal();
}

void KeelPulleyMenuLogic::setActive(bool active)
{
    if (!menu())
        return;
    if (menuValue(Active).toBool() != active)
        setMenuValue(Active, active);
    // As in Silica, the window filter (release point, time since the last
    // move) is there only while the logic has the menu active.
    m_registered = active;
    watchWindow();
}

// As in Silica: the menu is wanted open while it is enabled and visible and
// the view is past its inactive position on the menu side (a push-up menu
// also needs a content column with some height). Unreadable counts as no.
bool KeelPulleyMenuLogic::wanted(qreal y, qreal inactive) const
{
    if (!menuValue(Enabled).toBool() || !menuValue(Visible).toBool())
        return false;
    if (m_pullDown)
        return y < inactive;
    const auto *column = qobject_cast<QQuickItem *>(menuValue(ContentColumn).value<QObject *>());
    return column && column->height() > 0 && inactive < y;
}

qreal KeelPulleyMenuLogic::dragDistance() const
{
    if (!m_flickable || !menu() || !menuValue(Active).toBool())
        return 0;
    return qAbs(contentY() - menuReal(InactivePosition));
}

// The full-screen window item: the enclosing ApplicationWindow, else the
// window's content item.
QQuickItem *KeelPulleyMenuLogic::windowItem() const
{
    for (QQuickItem *p = m_flickable; p; p = p->parentItem()) {
        if (p->metaObject()->indexOfProperty("__silica_applicationwindow_instance") >= 0)
            return p;
    }
    return m_flickable && m_flickable->window() ? m_flickable->window()->contentItem() : nullptr;
}

void KeelPulleyMenuLogic::watchWindow()
{
    QQuickWindow *w = m_registered && m_flickable ? m_flickable->window() : nullptr;
    if (w == m_window)
        return;
    if (m_window)
        m_window->removeEventFilter(this);
    m_window = w;
    if (m_window)
        m_window->installEventFilter(this);
}

// Where the pointer was let go, and the time since it last moved.
bool KeelPulleyMenuLogic::eventFilter(QObject *watched, QEvent *event)
{
    Q_UNUSED(watched)
    switch (event->type()) {
    case QEvent::MouseMove:
    case QEvent::TouchUpdate:
        m_sinceMove.restart();
        break;
    case QEvent::MouseButtonRelease:
    case QEvent::TouchEnd: {
        auto *pe = static_cast<QPointerEvent *>(event);
        if (!pe->points().isEmpty())
            m_releasePos = pe->points().first().scenePosition();
        break;
    }
    default:
        break;
    }
    return false;
}

bool KeelPulleyMenuLogic::outOfBounds() const
{
    QQuickItem *w = windowItem();
    if (!m_flickable || !w)
        return false;
    qreal v = view(VerticalVelocity).toReal();
    const qreal t = m_sinceMove.isValid() ? m_sinceMove.elapsed() : 0;
    const QPointF s = w->mapFromScene(m_releasePos);
    const qreal p = keel::themeValue(this, "paddingMedium", 12);
    int angle = qRound(w->property("screenRotation").toReal());
    if (m_pullDown) {
        v = -v;
        angle += 180;
    }
    const qreal step = v * t / 1000;
    switch (((angle % 360) + 360) % 360) {
    case 0: return s.y() + step < p;
    case 180: return s.y() - step > w->height() - p;
    case 90: return s.x() - step > w->width() - p;
    case 270: return s.x() + step < p;
    default: return false;
    }
}

void KeelPulleyMenuLogic::draggingChanged()
{
    if (m_flickable && view(Dragging).toBool()) {
        m_permitted = menu() && menuValue(ActivationPermitted).toBool();
        if (!m_permitted)
            inhibit(); // PulleyMenuBase.qml lets go on release
    }
    update();
}

void KeelPulleyMenuLogic::inhibit()
{
    m_permitted = false;
    if (menu() && !menuValue(ActivationInhibited).toBool())
        setMenuValue(ActivationInhibited, true);
}

void KeelPulleyMenuLogic::inactivePositionChanged()
{
    const qreal now = menuReal(InactivePosition);
    // As in Silica, a push-up menu's rest never moves the view: the view
    // stays where it is as the content grows, at its top or at the old end.
    if (m_flickable && menu() && m_pullDown && !view(Moving).toBool()
        && !menuValue(Active).toBool() && qAbs(contentY() - m_rest) < 1)
        m_flickable->setProperty("contentY", now);
    m_rest = now;
}

void KeelPulleyMenuLogic::update()
{
    if (!m_flickable || !menu() || m_updating)
        return;
    if (menuValue(ChangingListView).toBool())
        return; // as in Silica: not while the list view lays itself out
    QPointer<KeelPulleyMenuLogic> self(this);
    m_updating = true;
    const qreal y = contentY();
    const qreal inactive = menuReal(InactivePosition);
    const bool dragging = view(Dragging).toBool();

    // As in Silica, the one place `active` changes: on to wanted only while
    // the view is dragged (a flick or an animation never opens the menu),
    // off as soon as it is not wanted, dragged or not.
    const bool wasActive = menuValue(Active).toBool();
    bool active = wasActive;
    const bool want = wanted(y, inactive);
    if (!wasActive && want && dragging)
        active = true;
    else if (wasActive && !want)
        active = false;
    if (active != wasActive)
        setActive(active);
    if (self && (active || wasActive))
        emit dragDistanceChanged();
    if (!self)
        return;

    // As in Silica, a page that fits is held at its bound while it moves
    // with the menu shut, unless the other end has a usable menu; the
    // change stops there (the write re-enters and is ignored).
    if (!active && (view(Moving).toBool() || view(FlickingVertically).toBool())
        && view(ContentHeight).toReal() <= m_flickable->height()) {
        const QObject *other = view(m_pullDown ? PushUpMenu : PullDownMenu).value<QObject *>();
        const QVariant bound = m_pullDown ? menuValue(MaxDragPosition) : view(OriginY);
        if (!(other && other->property("enabled").toBool() && other->property("visible").toBool())
            && bound.isValid() && (m_pullDown ? y > bound.toReal() : y < bound.toReal())) {
            m_flickable->setProperty("contentY", bound.toReal()); // back before it is drawn
            if (self)
                m_updating = false;
            return;
        }
    }

    if (!active && dragging && (m_pullDown ? y - inactive : inactive - y) > 1)
        inhibit(); // dragged from the inactive position into the content

    // As in Silica: once each time contentY lands exactly on the final
    // position, whatever brought it there (a drag, a flick, an animation).
    const bool atFinal = y == menuReal(FinalPosition);
    m_updating = false;
    if (atFinal && !m_atFinal) {
        m_atFinal = true;
        emit finalPositionReached();
    } else if (!atFinal) {
        m_atFinal = false;
    }
}

void KeelPulleyMenuLogic::monitorFlick()
{
    m_monitor = 1;
}

void KeelPulleyMenuLogic::flickEnded()
{
    m_monitor = 0;
}

void KeelPulleyMenuLogic::velocityChanged()
{
    if (m_monitor == 0 || !m_flickable || !menu())
        return;
    const qreal v = view(VerticalVelocity).toReal();
    const qreal gate = menuReal(SnapCalculationVelocity);
    if (m_monitor == 1) {
        if (qAbs(v) > gate)
            m_monitor = 2;
        return;
    }
    if (qAbs(v) >= gate)
        return;
    QPointer<KeelPulleyMenuLogic> self(this);
    const qreal decel = view(FlickDeceleration).toReal();
    const qreal y = contentY();
    const qreal inactive = menuReal(InactivePosition);
    if (decel > 0) {
        // Where the flick comes to rest at this deceleration. As in Silica
        // (whose menu-type read fails, so every menu takes this one test)
        // and as measured on the phone: snap when the rest lies above the
        // inactive position by less than _snapThreshold. A pull-down flick
        // that would carry a little way into the closed menu is cut and
        // eased to the rest (one that stops short is the menu's own snap at
        // movementEnded); a push-up flick that would stop a little short of
        // its menu is carried to it.
        const qreal rest = y + 0.5 * v * qAbs(v / decel) - 7 * (v < 0 ? -1 : 1);
        const qreal past = inactive - rest;
        if (past > 0 && past < menuReal(SnapThreshold))
            emit animateFlick(qSqrt(qAbs(2 * (y - inactive) / decel)), inactive);
    }
    if (self)
        m_monitor = 0;
}

// ---------------------------------------------------------------------------

KeelBounceEffect::KeelBounceEffect(QObject *parent)
    : QObject(parent)
{
}

KeelBounceEffect::~KeelBounceEffect()
{
    if (m_window)
        m_window->removeEventFilter(this);
}

void KeelBounceEffect::setFlickable(QQuickItem *flickable)
{
    if (flickable == m_flickable)
        return;
    if (m_flickable)
        disconnect(m_flickable, nullptr, this, nullptr);
    m_flickable = flickable;
    if (flickable) {
        connect(flickable, &QQuickItem::windowChanged, this, &KeelBounceEffect::watchWindow);
        connect(flickable, &QQuickItem::visibleChanged, this, &KeelBounceEffect::watchWindow);
        connect(flickable, &QQuickItem::enabledChanged, this, &KeelBounceEffect::watchWindow);
        if (flickable->metaObject()->indexOfSignal("interactiveChanged()") >= 0)
            connect(flickable, SIGNAL(interactiveChanged()), this, SLOT(watchWindow()));
    }
    watchWindow();
    emit flickableChanged();
}

// As in Silica, the effect watches the window only while its view is
// visible, enabled and interactive; leaving cancels a bounce.
void KeelBounceEffect::watchWindow()
{
    QQuickWindow *w = m_flickable && m_flickable->isVisible() && m_flickable->isEnabled()
                              && m_flickable->property("interactive").toBool()
                          ? m_flickable->window()
                          : nullptr;
    if (w == m_window)
        return;
    if (m_window)
        m_window->removeEventFilter(this);
    m_window = w;
    if (m_window)
        m_window->installEventFilter(this);
    m_pressed = false;
    cancel();
}

void KeelBounceEffect::cancel()
{
    // As in Silica: active off, the baseline back at the press point, then
    // the difference to 0.
    if (m_active) {
        m_active = false;
        emit activeChanged();
    }
    m_baseline = m_pressPos;
    setDifference(0);
}

void KeelBounceEffect::setDifference(qreal difference)
{
    if (qFuzzyCompare(difference + 1, m_difference + 1))
        return;
    m_difference = difference;
    emit differenceChanged();
}

// How far the pointer, at `pos` on one axis, has gone from the baseline
// beyond the bound the view is at; `direction` is +1 at the beginning, -1
// at the end, 0 when it does not count. As in Silica, whatever the bounds
// behaviour: the axis takes part when the view flicks along it or its
// content size is not the view's; content larger than the view bounces at
// either end; vertically, content that fits bounces only towards a pulley
// menu that is there (existence only), sideways not at all.
qreal KeelBounceEffect::overscroll(bool vertical, qreal pos, int *direction) const
{
    *direction = 0;
    QQuickItem *f = m_flickable;
    const qreal content = f->property(vertical ? "contentHeight" : "contentWidth").toReal();
    const qreal size = vertical ? f->height() : f->width();
    const int flickDirection = f->property("flickableDirection").toInt();
    const bool axis = (flickDirection & (vertical ? Qt::Vertical : Qt::Horizontal))
                      || (content > 0 && content != size);
    const bool larger = content > size;
    bool atBeginning = false;
    bool atEnd = false;
    if (axis && vertical) {
        atBeginning = f->property("atYBeginning").toBool()
                      && (larger || f->property("pullDownMenu").value<QObject *>());
        atEnd = f->property("atYEnd").toBool()
                && (larger || f->property("pushUpMenu").value<QObject *>());
    } else if (axis && larger) {
        atBeginning = f->property("atXBeginning").toBool();
        atEnd = f->property("atXEnd").toBool();
    }
    const qreal past = pos - (vertical ? m_baseline.y() : m_baseline.x());
    if (atBeginning && past > 0) {
        *direction = 1;
        return past;
    }
    if (atEnd && past < 0) {
        *direction = -1;
        return -past;
    }
    return 0;
}

// As in Silica: a recorded press sets the baseline to the press point; it
// arms the effect (P) when it lands in the view.
void KeelBounceEffect::press(const QPointF &scenePos)
{
    m_pressPos = m_flickable->mapFromScene(scenePos);
    m_baseline = m_pressPos;
    m_pressed = m_flickable->contains(m_pressPos);
}

// As in Silica: the overscroll counts from the baseline (the press point
// until activation). It activates once the overscroll reaches the start drag
// distance D: difference = the excess, and the baseline moves to the pointer
// shifted on along the drag by that excess (the other axis to the pointer).
// Active, the difference is the plain overscroll from there, D no longer
// subtracted. Sideways counts when it went further that way.
void KeelBounceEffect::track(const QPointF &scenePos)
{
    if (!m_flickable)
        return;
    const QPointF local = m_flickable->mapFromScene(scenePos);
    int dy = 0;
    int dx = 0;
    const qreal oy = overscroll(true, local.y(), &dy);
    const qreal ox = overscroll(false, local.x(), &dx);
    const bool sideways = ox > oy;
    const qreal o = sideways ? ox : oy;
    if (m_active) {
        setDifference(o);
        return;
    }
    const qreal threshold = QGuiApplication::styleHints()->startDragDistance();
    if (o <= 0 || o < threshold)
        return;
    const qreal excess = o - threshold;
    m_baseline = local;
    if (sideways)
        m_baseline.rx() += dx * excess;
    else
        m_baseline.ry() += dy * excess;
    m_active = true;
    emit activeChanged();
    setDifference(excess);
}

// A mouse event made from a touch: the touch event itself is handled.
static bool fromTouch(const QEvent *event)
{
    const QInputDevice *device = static_cast<const QPointerEvent *>(event)->device();
    return device && device->type() == QInputDevice::DeviceType::TouchScreen;
}

// As in Silica: whether the view is at a bound on an axis that may bounce
// (the axis flicks, or its content size is not the view's).
bool KeelBounceEffect::atBound() const
{
    QQuickItem *f = m_flickable;
    if (!f)
        return false;
    const int flickDirection = f->property("flickableDirection").toInt();
    const qreal height = f->property("contentHeight").toReal();
    const qreal width = f->property("contentWidth").toReal();
    const bool vertical = (flickDirection & Qt::Vertical) || (height > 0 && height != f->height());
    const bool horizontal = (flickDirection & Qt::Horizontal) || (width > 0 && width != f->width());
    return (vertical && (f->property("atYBeginning").toBool() || f->property("atYEnd").toBool()))
           || (horizontal && (f->property("atXBeginning").toBool() || f->property("atXEnd").toBool()));
}

// As in Silica: another item that holds the pointer and keeps its grab.
static bool foreignKeptGrab(const QPointerEvent *event, const QQuickItem *flickable)
{
    if (event->points().isEmpty())
        return false;
    const auto *grabber = qobject_cast<const QQuickItem *>(event->exclusiveGrabber(event->points().first()));
    return grabber && grabber != flickable && (grabber->keepMouseGrab() || grabber->keepTouchGrab());
}

// As in Silica, mouse or touch (the first touch point), every event the
// window gets, never consumed:
//  - with the view at no bound (on an axis that may bounce) an active effect
//    is cancelled and the event goes no further: a press there is not
//    recorded, so a drag that starts mid-list never bounces;
//  - with the press flag P clear only a press counts, with P set a press
//    does not (the first recorded press holds until P is cleared);
//  - another item keeping its grab of the pointer cancels and clears P;
//  - a press records the baseline and sets P when it lands in the view; a
//    move follows the move rule; a release or cancel clears P and cancels.
// The pressed-inside test and the points are in the view's coordinates
// (native mixes item-local and window points: a phone probe decides).
bool KeelBounceEffect::eventFilter(QObject *watched, QEvent *event)
{
    Q_UNUSED(watched)
    enum { None, Press, Move, Release } kind = None;
    switch (event->type()) {
    case QEvent::MouseButtonPress:
        kind = fromTouch(event) ? None : Press;
        break;
    case QEvent::TouchBegin:
        kind = Press;
        break;
    case QEvent::MouseMove:
        kind = fromTouch(event) ? None : Move;
        break;
    case QEvent::TouchUpdate:
        kind = Move;
        break;
    case QEvent::MouseButtonRelease:
        kind = fromTouch(event) ? None : Release;
        break;
    case QEvent::TouchEnd:
    case QEvent::TouchCancel:
        kind = Release;
        break;
    default:
        break;
    }
    if (kind == None)
        return false;
    const auto *pe = static_cast<QPointerEvent *>(event);
    if (!m_flickable || !m_window || pe->points().isEmpty() || !atBound()) {
        cancel();
        return false;
    }
    if (kind == Press ? m_pressed : !m_pressed)
        return false;
    if (foreignKeptGrab(pe, m_flickable)) {
        cancel();
        m_pressed = false;
        return false;
    }
    const QPointF scenePos = pe->points().first().scenePosition();
    switch (kind) {
    case Press:
        press(scenePos);
        break;
    case Move:
        track(scenePos);
        break;
    default:
        m_pressed = false;
        cancel();
        break;
    }
    return false;
}
