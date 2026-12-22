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
    // A push-up menu never pulls a view away from its top. While the content
    // is still shorter than the view, the menu rests at the top too; following
    // it as the content grew opened every new page at the end of its list.
    const bool keepTop = !m_pullDown && m_flickable && m_flickable->property("atYBeginning").toBool();
    if (m_flickable && menu() && !keepTop && !m_flickable->property("moving").toBool()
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
    if (!active && dragging && (m_pullDown ? y - inactive : inactive - y) > 1) {
        // Dragged from the inactive position into the content.
        inhibit();
        const char *other = m_pullDown ? "pushUpMenu" : "pullDownMenu";
        if (m_flickable->property("contentHeight").toReal() <= m_flickable->height()
            && !m_flickable->property(other).value<QObject *>()) {
            m_flickable->setProperty("contentY", inactive); // back before it is drawn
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
    if (flickable)
        connect(flickable, &QQuickItem::windowChanged, this, &KeelBounceEffect::watchWindow);
    watchWindow();
    emit flickableChanged();
}

void KeelBounceEffect::watchWindow()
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

// As in Silica, the vertical axis bounces only when the view flicks along
// it and its content is larger than the view; content that fits bounces
// only under a pulley menu.
bool KeelBounceEffect::bouncesVertically() const
{
    const int direction = m_flickable->property("flickableDirection").toInt();
    const bool automatic = direction == 0 || (direction & 0xc); // Auto, AutoIfNeeded
    if (!automatic && !(direction & Qt::Vertical))
        return false;
    if (m_flickable->property("contentHeight").toReal() > m_flickable->height())
        return true;
    return m_flickable->property("pullDownMenu").value<QObject *>()
           || m_flickable->property("pushUpMenu").value<QObject *>();
}

// The flickable stops at its bounds; the effect measures how far the
// pointer keeps going past the point where the bound was reached.
void KeelBounceEffect::track(const QPointF &scenePos)
{
    // Only views that stop at their bounds bounce; with DragOverBounds (a
    // pulley menu can open) the content itself follows the pointer.
    if (!m_flickable || !m_flickable->property("interactive").toBool()
        || m_flickable->property("boundsBehavior").toInt() != 0 || !bouncesVertically())
        return;
    const QPointF local = m_flickable->mapFromScene(scenePos);
    const qreal y = m_flickable->property("contentY").toReal();
    const qreal originY = m_flickable->property("originY").toReal();
    const qreal top = originY - m_flickable->property("topMargin").toReal();
    const qreal bottom = originY + m_flickable->property("contentHeight").toReal()
                         + m_flickable->property("bottomMargin").toReal() - m_flickable->height();
    const int edge = y <= top + 0.5 ? -1 : (y >= qMax(top, bottom) - 0.5 ? 1 : 0);
    if (edge == 0) {
        m_hasEdge = false;
        setDifference(0);
        return;
    }
    if (!m_hasEdge || edge != m_edge) {
        m_hasEdge = true;
        m_edge = edge;
        m_edgeY = local.y();
    }
    const qreal past = edge < 0 ? local.y() - m_edgeY : m_edgeY - local.y();
    if (past < 0)
        m_edgeY = local.y();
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
        m_hasEdge = false;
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
        m_hasEdge = false;
        setDifference(0);
        return false;
    default:
        return false;
    }
}
