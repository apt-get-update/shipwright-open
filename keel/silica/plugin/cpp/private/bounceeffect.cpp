// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see bounceeffect.h.

#include "bounceeffect.h"

#include <QGuiApplication>
#include <QMouseEvent>
#include <QStyleHints>
#include <QTouchEvent>
#include <QtMath>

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
//    recorded, so a drag that starts mid-list never bounces. Not as in
//    Silica: P is cleared too. A release there left it set, so the next press,
//    at the other end, counted from the old place: a list swiped up and then
//    down went dim at once and came back;
//  - with the press flag P clear only a press counts, with P set a press
//    does not;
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
        m_pressed = false;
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
