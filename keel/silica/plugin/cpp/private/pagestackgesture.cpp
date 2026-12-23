// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see pagestackgesture.h.

#include "pagestackgesture.h"
#include "keeltheme.h"

#include <QFileInfo>
#include <QGuiApplication>
#include <QMouseEvent>
#include <QTouchEvent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QStyleHints>
#include <QUrl>
#include <QtMath>

// As in Silica: the left mouse button only (the control base takes every
// one); the gesture takes touch too.
KeelPageStackBase::KeelPageStackBase(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
    setAcceptedMouseButtons(Qt::LeftButton);
    setFiltersChildMouseEvents(true);
    setAcceptTouchEvents(true);
}

void KeelPageStackBase::setDepth(int depth)
{
    if (depth == m_depth)
        return;
    m_depth = depth;
    emit depthChanged();
}

void KeelPageStackBase::setBackNavigation(bool b)
{
    if (b == m_back)
        return;
    m_back = b;
    emit backNavigationChanged();
    updateDifferences(); // the distances depend on it
}

void KeelPageStackBase::setForwardNavigation(bool f)
{
    if (f == m_forward)
        return;
    m_forward = f;
    emit forwardNavigationChanged();
    updateDifferences();
}

void KeelPageStackBase::setNavigationStyle(KeelPageNavigation::Style style)
{
    if (style == m_style)
        return;
    const bool wasHorizontal = horizontalNavigationStyle();
    m_style = style;
    emit navigationStyleChanged();
    if (horizontalNavigationStyle() != wasHorizontal)
        emit horizontalNavigationStyleChanged();
}

void KeelPageStackBase::setNoGrabbing(bool noGrabbing)
{
    if (noGrabbing == m_noGrabbing)
        return;
    m_noGrabbing = noGrabbing;
    emit noGrabbingChanged();
}

void KeelPageStackBase::setOngoingTransitionCount(int count)
{
    if (count == m_transitionCount)
        return;
    const bool wasBusy = isBusy();
    m_transitionCount = count;
    emit ongoingTransitionCountChanged();
    if (isBusy() != wasBusy)
        emit busyChanged();
}

void KeelPageStackBase::setCurrentContainer(QQuickItem *container)
{
    if (container == m_container.data())
        return;
    m_container = container;
    emit currentContainerChanged();
}

void KeelPageStackBase::setCurrentPage(QQuickItem *page)
{
    if (page == m_page.data())
        return;
    m_page = page;
    emit currentPageChanged();
}

// Split at the last dot, the dots before it become directories, ".qml" is
// appended; the local file URL of the first import path that has the file,
// else the name as it came.
QString KeelPageStackBase::resolveImportPage(const QString &source) const
{
    QQmlEngine *engine = qmlEngine(this);
    const int dot = source.lastIndexOf(QLatin1Char('.'));
    if (!engine || dot <= 0)
        return source;
    const QString relative = source.left(dot).replace(QLatin1Char('.'), QLatin1Char('/'))
                             + QLatin1Char('/') + source.mid(dot + 1) + QStringLiteral(".qml");
    for (const QString &path : engine->importPathList()) {
        const QString file = path + QLatin1Char('/') + relative;
        if (QFileInfo::exists(file))
            return QUrl::fromLocalFile(file).toString();
    }
    return source;
}

// The pointer as the pages get it: its scene position mapped into the item,
// plus the current container's position, mapped into the current page.
// Pages turn themselves to their orientation while the stack stays in the
// screen's, so in landscape the stack's own axes are the page's turned by
// 90 degrees (a swipe along the page was a swipe across it, and scrolling a
// list could navigate back); the container's position keeps the frame
// still while the drag moves the container.
bool KeelPageStackBase::mapPointer(const QPointF &scenePos, QPointF *pos) const
{
    QQuickItem *container = currentContainer();
    QQuickItem *page = currentPage();
    if (!container || !page || !isVisible() || !parentItem())
        return false;
    *pos = mapToItem(page, mapFromScene(scenePos) + container->position());
    return true;
}

// Another item holds the pointer and keeps it (a Flickable dragging, a
// MouseArea with preventStealing). As in Silica only keepMouseGrab counts:
// an item that keeps just the touch grab is no conflict.
bool KeelPageStackBase::grabConflict() const
{
    if (!m_event || !m_point)
        return false;
    auto *grabItem = qobject_cast<const QQuickItem *>(m_event->exclusiveGrabber(*m_point));
    return grabItem && grabItem != this && grabItem->keepMouseGrab();
}

// The swipe's take-over distance: 1.5 x Theme.startDragDistance, floored.
qreal KeelPageStackBase::captureThreshold() const
{
    return qFloor(1.5 * keel::themeValue(this, "startDragDistance",
                                         QGuiApplication::styleHints()->startDragDistance()));
}

// As in Silica: no "already pressed" guard. Every call stores the origin
// and, when the press may navigate, latches and emits pressed() and
// pressedChanged() again: one press runs it once for each child it is
// offered to and once more from the item's own handler when no child took
// it. The latches and the captured and blocked flags are left alone; only
// reset() clears them.
bool KeelPageStackBase::handlePress(const QPointF &pos)
{
    m_origin = pos;
    // Theme.startDragDistance by name once for the press, not on every move.
    m_threshold = captureThreshold();
    if (!grabConflict() && (m_back || m_forward || m_noGrabbing)) {
        m_pressed = true;
        emit pressed();
        emit pressedChanged();
    }
    return m_pressed;
}

// Keel's guard against a press that never saw its release (the window lost
// the pointer): a new press event ends what is left of the last one. The
// same press seen again (another child, the item itself) is not new.
void KeelPageStackBase::beginPress(const QPointerEvent *event)
{
    const quint64 stamp = event->timestamp();
    if (m_pressSeen && stamp == m_pressStamp)
        return;
    if (m_pressed || m_captured || m_blocked)
        reset();
    m_pressSeen = true;
    m_pressStamp = stamp;
}

// As in Silica: the swipe takes the pointer after 1.5 times the start drag
// distance along the navigation axis; in the horizontal style one that went
// that far across the axis first leaves the whole press to the view below
// (a list scrolls), and every move towards a direction the page cannot go
// moves the origin there (a turn back counts from the turning point). After
// the take-over, a direction the page can go takes the pointer's place as
// its origin on its first move (its way is 0 there), then counts from it:
// back along the navigation axis, forward along x in both styles.
bool KeelPageStackBase::handleMove(const QPointF &pos)
{
    if (!m_pressed && !m_noGrabbing)
        return m_grabbing;
    if (!m_noGrabbing && grabConflict()) {
        reset();
        return false;
    }
    QPointF delta = pos - m_origin;
    if (!m_captured) {
        if (m_blocked)
            return false;
        if (m_threshold < 0)  // a move without a press first
            m_threshold = captureThreshold();
        const qreal threshold = m_threshold;
        const bool horizontal = horizontalNavigationStyle();
        // Across the axis first: horizontal style only.
        if (horizontal && qAbs(delta.y()) > qAbs(delta.x()) && qAbs(delta.y()) > threshold) {
            m_blocked = true;
            return false;
        }
        // Towards a direction the page cannot go, however short: the origin
        // moves to the pointer on both axes. Forward is left in both
        // styles; back is right in the horizontal style only.
        if ((!m_forward && delta.x() < 0) || (!m_back && horizontal && delta.x() > 0)) {
            m_origin = pos;
            return false;
        }
        // Vertical style: a forward swipe (left) takes over sideways before
        // up and down, which are both back navigation.
        if (horizontal || (m_forward && delta.x() < -threshold)) {
            if (qAbs(delta.x()) <= threshold)
                return false;
            m_origin.setX(pos.x());
        } else if (m_back && qAbs(delta.y()) > threshold) {
            m_origin.setY(pos.y());
        } else {
            return false;
        }
        m_captured = true;
        // As in Silica: the capture move neither takes the pointer nor
        // moves the page (the child still gets it); the next one does.
        if (!m_noGrabbing)
            return m_grabbing;
    } else if (!m_grabbing && !m_noGrabbing) {
        _grabMouse();
    }
    delta = pos - m_origin;
    bool latched = false;
    if (m_back && !m_backLatched) {
        m_backOrigin = alongAxis(delta);
        m_backLatched = latched = true;
    }
    if (m_forward && !m_forwardLatched) {
        m_forwardOrigin = alongX(delta);
        m_forwardLatched = latched = true;
    }
    if (latched && delta == m_delta)
        updateDifferences();
    setDelta(delta);
    // As in Silica: without the pointer, a press that did not latch (another
    // item held it) latches on the first move that gets here.
    if (m_noGrabbing && !m_pressed) {
        m_pressed = true;
        emit pressed();
        emit pressedChanged();
    }
    return m_grabbing;
}

void KeelPageStackBase::handleRelease()
{
    if (m_pressed) {
        m_pressed = false;
        emit pressedChanged();
        emit released();
    }
    if (m_grabbing) {
        m_grabbing = false;
        if (QQuickWindow *w = window(); w && w->mouseGrabberItem() == this)
            ungrabMouse();
        ungrabTouchPoints();
        setKeepMouseGrab(false);
        setKeepTouchGrab(false);
    }
    reset();
}

// Take the pointer: the point being dispatched (a touch point on a phone,
// also when it reached the child as a synthesized mouse event), else the
// mouse.
void KeelPageStackBase::_grabMouse()
{
    if (m_event && m_point)
        m_event->setExclusiveGrabber(*m_point, this);
    else
        grabMouse();
    setKeepMouseGrab(true);
    setKeepTouchGrab(true);
    m_grabbing = true;
}

// The shared cancel: also after a release, and when another item takes the
// pointer.
void KeelPageStackBase::reset()
{
    m_pressSeen = false;
    m_captured = false;
    m_grabbing = false;
    m_blocked = false;
    m_backLatched = m_forwardLatched = false;
    if (m_pressed) {
        m_pressed = false;
        emit pressedChanged();
        emit canceled();
    }
    setKeepMouseGrab(false);
    setKeepTouchGrab(false);
    m_delta = QPointF();
    updateDifferences();
}

void KeelPageStackBase::setDelta(const QPointF &delta)
{
    if (delta == m_delta)
        return;
    m_delta = delta;
    updateDifferences();
}

// Only the directions the page can go, and only those of its navigation
// style: a drag that turns round past its start, towards a direction the
// page cannot navigate (the last page has no forward), does not move the
// page that way (it stays at 0). Ungated, the last page slid off, nothing
// navigated on release and the page below stayed drawn beside it. Vertical
// style: up and down both go back.
void KeelPageStackBase::updateDifferences()
{
    const bool horizontal = horizontalNavigationStyle();
    const qreal left = m_back && horizontal ? qMax<qreal>(0, backDelta().x()) : 0;
    const qreal right = m_forward ? qMax<qreal>(0, -forwardDelta().x()) : 0;
    const qreal up = m_back && !horizontal ? qMax<qreal>(0, backDelta().y()) : 0;
    const qreal down = m_back && !horizontal ? qMax<qreal>(0, -backDelta().y()) : 0;
    if (left != m_left) {
        m_left = left;
        emit backFlickDifferenceChanged();
    }
    if (right != m_right) {
        m_right = right;
        emit forwardFlickDifferenceChanged();
    }
    if (up != m_up) {
        m_up = up;
        emit upFlickDifferenceChanged();
    }
    if (down != m_down) {
        m_down = down;
        emit downFlickDifferenceChanged();
    }
}

bool KeelPageStackBase::dispatch(QPointerEvent *event, const QEventPoint &point, QEvent::Type type,
                                 bool *result)
{
    // As in Silica: a release ends the gesture at once, with no container
    // or page needed, and its point does not move the page (the last move
    // set the distances).
    if (type == QEvent::MouseButtonRelease || type == QEvent::TouchEnd) {
        handleRelease();
        *result = false;
        return true;
    }
    QPointF pos;
    if (!mapPointer(point.scenePosition(), &pos))
        return false;
    m_event = event;
    m_point = &point;
    switch (type) {
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin:
        m_pointId = point.id();
        *result = handlePress(pos);
        break;
    default:
        *result = handleMove(pos);
        break;
    }
    m_event = nullptr;
    m_point = nullptr;
    return true;
}

// The point of the press being followed; a touch event's own state for it
// (a touch event carries every finger).
static const QEventPoint *followedPoint(QPointerEvent *event, int id, QEvent::Type *type)
{
    for (int i = 0; i < event->pointCount(); ++i) {
        const QEventPoint &point = event->point(i);
        if (event->isSinglePointEvent())
            return &point;
        if (point.id() != id)
            continue;
        switch (point.state()) {
        case QEventPoint::Pressed:
            *type = QEvent::TouchBegin;
            break;
        case QEventPoint::Released:
            *type = QEvent::TouchEnd;
            break;
        default:
            *type = QEvent::TouchUpdate;
            break;
        }
        return &point;
    }
    return nullptr;
}

bool KeelPageStackBase::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    Q_UNUSED(item)
    if (!isEnabled() || !isVisible())
        return false;
    QEvent::Type type = event->type();
    switch (type) {
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin: {
        auto *pe = static_cast<QPointerEvent *>(event);
        if (pe->pointCount() < 1 || m_grabbing)
            return false;
        beginPress(pe);
        bool result = false;
        dispatch(pe, pe->point(0), type, &result);
        return false;
    }
    case QEvent::MouseMove:
    case QEvent::TouchUpdate:
    case QEvent::MouseButtonRelease:
    case QEvent::TouchEnd: {
        // Once it took the pointer the item gets the events itself.
        if (m_grabbing)
            return false;
        auto *pe = static_cast<QPointerEvent *>(event);
        const QEventPoint *point = followedPoint(pe, m_pointId, &type);
        if (!point || type == QEvent::TouchBegin)
            return false;
        bool result = false;
        if (!dispatch(pe, *point, type, &result))
            return false;
        // As in Silica: from the move that takes the pointer (the one after
        // the capture move) the child no longer gets it.
        return result;
    }
    case QEvent::TouchCancel:
        if (!m_grabbing)
            reset();
        return false;
    case QEvent::UngrabMouse:
        // Another item took the pointer.
        if (QQuickWindow *w = window(); w && w->mouseGrabberItem() && w->mouseGrabberItem() != this)
            reset();
        return false;
    default:
        return false;
    }
}

// As in Silica: the item's own press, moves and release stay accepted,
// whether the press latched or not (the item keeps the press no child
// took). A press the filter already ran for children runs once more here.
void KeelPageStackBase::mousePressEvent(QMouseEvent *event)
{
    bool result = false;
    if (!m_grabbing) {
        beginPress(event);
        dispatch(event, event->point(0), QEvent::MouseButtonPress, &result);
    }
    event->accept();
}

void KeelPageStackBase::mouseMoveEvent(QMouseEvent *event)
{
    bool result = false;
    dispatch(event, event->point(0), QEvent::MouseMove, &result);
    event->accept();
}

void KeelPageStackBase::mouseReleaseEvent(QMouseEvent *event)
{
    bool result = false;
    dispatch(event, event->point(0), QEvent::MouseButtonRelease, &result);
    event->accept();
}

void KeelPageStackBase::mouseUngrabEvent()
{
    reset();
}

void KeelPageStackBase::touchEvent(QTouchEvent *event)
{
    if (!m_grabbing) {
        event->ignore();
        return;
    }
    if (event->type() == QEvent::TouchCancel) {
        reset();
        event->accept();
        return;
    }
    QEvent::Type type = event->type();
    if (const QEventPoint *point = followedPoint(event, m_pointId, &type); point && type != QEvent::TouchBegin) {
        bool result = false;
        dispatch(event, *point, type, &result);
    }
    event->accept();
}

void KeelPageStackBase::touchUngrabEvent()
{
    reset();
}
