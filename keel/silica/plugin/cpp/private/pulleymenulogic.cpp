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
    if (flickable) {
        m_connections << connect(flickable, SIGNAL(contentYChanged()), this, SLOT(update()));
        m_connections << connect(flickable, SIGNAL(movingChanged()), this, SLOT(update()));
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
        m_rest = menuReal("_inactivePosition");
    }
    emit flickableChanged();
    update();
}

void KeelPulleyMenuLogic::setPullDownType(bool pullDown)
{
    if (pullDown == m_pullDown)
        return;
    m_pullDown = pullDown;
    emit pullDownTypeChanged();
    update();
}

qreal KeelPulleyMenuLogic::menuReal(const char *name) const
{
    return menu() ? menu()->property(name).toReal() : 0;
}

qreal KeelPulleyMenuLogic::contentY() const
{
    return m_flickable ? m_flickable->property("contentY").toReal() : 0;
}

void KeelPulleyMenuLogic::setActive(bool active)
{
    if (menu() && menu()->property("active").toBool() != active)
        menu()->setProperty("active", active);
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
    QQuickWindow *w = m_flickable ? m_flickable->window() : nullptr;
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
    qreal v = m_flickable->property("verticalVelocity").toReal();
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
    if (m_flickable && m_flickable->property("dragging").toBool()) {
        m_permitted = menu() && menu()->property("_activationPermitted").toBool();
        if (!m_permitted)
            inhibit(); // PulleyMenuBase.qml lets go on release
    }
    update();
}

void KeelPulleyMenuLogic::inhibit()
{
    m_permitted = false;
    if (menu() && !menu()->property("_activationInhibited").toBool())
        menu()->setProperty("_activationInhibited", true);
}

void KeelPulleyMenuLogic::inactivePositionChanged()
{
    const qreal now = menuReal("_inactivePosition");
    // As in Silica, a push-up menu's rest never moves the view: the view
    // stays where it is as the content grows, at its top or at the old end.
    if (m_flickable && menu() && m_pullDown && !m_flickable->property("moving").toBool()
        && !menu()->property("active").toBool() && qAbs(contentY() - m_rest) < 1)
        m_flickable->setProperty("contentY", now);
    m_rest = now;
}

void KeelPulleyMenuLogic::update()
{
    if (!m_flickable || !menu())
        return;
    const qreal y = contentY();
    const qreal inactive = menuReal("_inactivePosition");
    const qreal d = qMax<qreal>(0.0, m_pullDown ? inactive - y : y - inactive);
    if (!qFuzzyCompare(d + 1, m_dragDistance + 1)) {
        m_dragDistance = d;
        emit dragDistanceChanged();
    }

    const bool dragging = m_flickable->property("dragging").toBool();
    const bool moving = m_flickable->property("moving").toBool();
    const bool active = menu()->property("active").toBool();
    if (!active && dragging && (m_pullDown ? y - inactive : inactive - y) > 1)
        inhibit(); // dragged from the inactive position into the content
    // As in Silica, a page that fits is held at its bound while it moves
    // with the menu shut, unless the other end has a usable menu.
    if (!active && (moving || m_flickable->property("flickingVertically").toBool())
        && m_flickable->property("contentHeight").toReal() <= m_flickable->height()) {
        const QObject *other = m_flickable->property(m_pullDown ? "pushUpMenu" : "pullDownMenu").value<QObject *>();
        const QVariant bound = m_pullDown ? menu()->property("_maxDragPosition") : m_flickable->property("originY");
        if (!(other && other->property("enabled").toBool() && other->property("visible").toBool())
            && bound.isValid() && (m_pullDown ? y > bound.toReal() : y < bound.toReal())) {
            m_flickable->setProperty("contentY", bound.toReal()); // back before it is drawn
            return;
        }
    }
    if (!active && dragging && m_permitted && d > 0.5)
        setActive(true);
    else if (active && d < 0.5 && !dragging && !moving)
        setActive(false);

    // As in Silica: once each time contentY lands exactly on the final
    // position, whatever brought it there (a drag, a flick, an animation).
    const bool atFinal = y == menuReal("_finalPosition");
    if (atFinal && !m_atFinal)
        emit finalPositionReached();
    m_atFinal = atFinal;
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
    const qreal v = m_flickable->property("verticalVelocity").toReal();
    const qreal gate = menuReal("_snapCalculationVelocity");
    if (m_monitor == 1) {
        if (qAbs(v) > gate)
            m_monitor = 2;
        return;
    }
    if (qAbs(v) >= gate)
        return;
    QPointer<KeelPulleyMenuLogic> self(this);
    const qreal decel = m_flickable->property("flickDeceleration").toReal();
    const qreal y = contentY();
    const qreal inactive = menuReal("_inactivePosition");
    if (decel > 0) {
        // Where the flick comes to rest at this deceleration.
        const qreal rest = y + 0.5 * v * qAbs(v / decel) - 7 * (v < 0 ? -1 : 1);
        const qreal past = m_pullDown ? rest - inactive : inactive - rest;
        if (past > 0 && past < menuReal("_snapThreshold"))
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
    m_hasEdgeX = false;
    m_hasEdgeY = false;
    setDifference(0);
}

void KeelBounceEffect::setDifference(qreal difference)
{
    const bool wasActive = active();
    if (qFuzzyCompare(difference + 1, m_difference + 1))
        return;
    m_difference = difference;
    emit differenceChanged();
    if (wasActive != active())
        emit activeChanged();
}

// How far the pointer, at `pos` on one axis, has gone on past the bound the
// view is at, from where it was when the view reached it. As in Silica,
// whatever the bounds behaviour: the axis takes part when the view flicks
// along it or its content size is not the view's; content larger than the
// view bounces at either end; vertically, content that fits bounces only
// towards a pulley menu that is there (existence only), sideways not at all.
qreal KeelBounceEffect::overscroll(bool vertical, qreal pos)
{
    QQuickItem *f = m_flickable;
    const qreal content = f->property(vertical ? "contentHeight" : "contentWidth").toReal();
    const qreal size = vertical ? f->height() : f->width();
    const int direction = f->property("flickableDirection").toInt();
    const bool axis = (direction & (vertical ? Qt::Vertical : Qt::Horizontal))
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
    bool &hasEdge = vertical ? m_hasEdgeY : m_hasEdgeX;
    qreal &edge = vertical ? m_edgeY : m_edgeX;
    if (!atBeginning && !atEnd) {
        hasEdge = false;
        return 0;
    }
    if (!hasEdge) {
        hasEdge = true;
        edge = pos;
    }
    const qreal past = pos - edge;
    if (atBeginning && past > 0)
        return past;
    if (atEnd && past < 0)
        return -past;
    edge = pos; // back towards the content: the baseline follows
    return 0;
}

// The effect measures how far the pointer keeps going past the point where
// the bound was reached; sideways counts when it went further that way.
void KeelBounceEffect::track(const QPointF &scenePos)
{
    if (!m_flickable)
        return;
    const QPointF local = m_flickable->mapFromScene(scenePos);
    const qreal past = qMax(overscroll(true, local.y()), overscroll(false, local.x()));
    // As in Silica, the first start drag distance past the bound does not count.
    setDifference(qMax<qreal>(0.0, past - QGuiApplication::styleHints()->startDragDistance()));
}

bool KeelBounceEffect::eventFilter(QObject *watched, QEvent *event)
{
    Q_UNUSED(watched)
    if (!m_flickable)
        return false;
    QPointF pos;
    switch (event->type()) {
    case QEvent::MouseButtonPress: {
        pos = static_cast<QMouseEvent *>(event)->scenePosition();
        const QPointF local = m_flickable->mapFromScene(pos);
        m_pressed = m_flickable->isVisible() && m_flickable->contains(local);
        m_hasEdgeX = false;
        m_hasEdgeY = false;
        return false;
    }
    case QEvent::MouseMove:
        if (m_pressed)
            track(static_cast<QMouseEvent *>(event)->scenePosition());
        return false;
    case QEvent::MouseButtonRelease:
    case QEvent::TouchEnd:
    case QEvent::TouchCancel:
    case QEvent::UngrabMouse:
        m_pressed = false;
        cancel();
        return false;
    default:
        return false;
    }
}
