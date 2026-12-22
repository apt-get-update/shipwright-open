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

// A control: accepts every mouse button (the base), the gesture takes
// touch too.
KeelPageStackBase::KeelPageStackBase(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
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

void KeelPageStackBase::setNavigationStyle(int style)
{
    if (style == m_style)
        return;
    const bool wasHorizontal = horizontalNavigationStyle();
    m_style = style;
    emit navigationStyleChanged();
    if (horizontalNavigationStyle() != wasHorizontal)
        emit horizontalNavigationStyleChanged();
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

// The pointer's way from the press, in the current page's frame: pages turn
// themselves to their orientation while the stack stays in the screen's, so
// in landscape the stack's own axes are the page's turned by 90 degrees (a
// swipe along the page was a swipe across it, and scrolling a list could
// navigate back).
QPointF KeelPageStackBase::deltaTo(const QPointF &scenePos) const
{
    const QQuickItem *frame = currentPage();
    if (!frame)
        frame = this;
    return frame->mapFromScene(scenePos) - frame->mapFromScene(m_pressScenePos);
}

// As in Silica: the swipe takes the pointer after 1.5 times the start drag
// distance along the navigation axis; one that went that far across the axis
// first leaves the whole press to the view below (a list scrolls).
bool KeelPageStackBase::wantsDrag(const QPointF &delta)
{
    const qreal threshold = qFloor(1.5 * keel::themeValue(this, "startDragDistance",
                                                          QGuiApplication::styleHints()->startDragDistance()));
    const bool horizontal = horizontalNavigationStyle();
    const qreal along = horizontal ? delta.x() : delta.y();
    const qreal across = horizontal ? delta.y() : delta.x();
    if (qAbs(across) > qAbs(along) && qAbs(across) > threshold) {
        m_tracking = false; // until the next press
        return false;
    }
    if (qAbs(along) <= threshold)
        return false;
    if (horizontal)
        return along > 0 ? m_back : m_forward;
    // Vertical style: up and down are both back navigation.
    return m_back;
}

void KeelPageStackBase::setDelta(const QPointF &delta)
{
    if (delta == m_delta)
        return;
    m_delta = delta;
    updateDifferences();
}

// Only the directions the page can go: a drag that turns round past its
// start, towards a direction the page cannot navigate (the last page has no
// forward), does not move the page that way (it stays at 0). Ungated, the
// last page slid off, nothing navigated on release and the page below
// stayed drawn beside it. Vertical style: up and down both go back.
void KeelPageStackBase::updateDifferences()
{
    const qreal left = m_back ? qMax<qreal>(0, backDelta().x()) : 0;
    const qreal right = m_forward ? qMax<qreal>(0, -forwardDelta().x()) : 0;
    const qreal up = m_back ? qMax<qreal>(0, backDelta().y()) : 0;
    const qreal down = m_back ? qMax<qreal>(0, -backDelta().y()) : 0;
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

bool KeelPageStackBase::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    Q_UNUSED(item)
    if (!isEnabled() || !isVisible())
        return false;
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin: {
        auto *pe = static_cast<QPointerEvent *>(event);
        if (pe->pointCount() < 1 || m_pressed)
            return false;
        m_pressScenePos = pe->point(0).scenePosition();
        m_backLatched = m_forwardLatched = false;
        m_pointId = pe->point(0).id();
        m_tracking = true;
        return false;
    }
    case QEvent::MouseMove:
    case QEvent::TouchUpdate: {
        if (!m_tracking || m_pressed)
            return false;
        auto *pe = static_cast<QPointerEvent *>(event);
        const QEventPoint *point = nullptr;
        for (int i = 0; i < pe->pointCount(); ++i) {
            if (event->type() == QEvent::MouseMove || pe->point(i).id() == m_pointId) {
                point = &pe->point(i);
                break;
            }
        }
        if (!point)
            return false;
        // A child that keeps its grab (preventStealing) keeps the drag.
        const QObject *grabber = pe->exclusiveGrabber(*point);
        if (auto *grabItem = qobject_cast<const QQuickItem *>(grabber); grabItem && grabItem != this
                && (grabItem->keepMouseGrab() || grabItem->keepTouchGrab()))
            return false;
        const QPointF delta = deltaTo(point->scenePosition());
        if (!wantsDrag(delta))
            return false;
        // Take the point the event carries (a touch point on a phone, also
        // when it reached the child as a synthesized mouse event).
        pe->setExclusiveGrabber(*point, this);
        setKeepMouseGrab(true);
        setKeepTouchGrab(true);
        m_pressed = true;
        emit pressedChanged();
        emit pressed();
        // The capture move itself does not move the page (the origins are
        // still unset): only the way after the next move does.
        setDelta(delta);
        return true;
    }
    case QEvent::MouseButtonRelease:
    case QEvent::TouchEnd:
    case QEvent::TouchCancel:
        if (!m_pressed)
            m_tracking = false;
        return false;
    default:
        return false;
    }
}

void KeelPageStackBase::mouseMoveEvent(QMouseEvent *event)
{
    if (!m_pressed) {
        event->ignore();
        return;
    }
    moveTo(event->scenePosition());
}

// A move after the capture: as in Silica, a direction the page can go
// takes the pointer's place on the navigation axis as its origin on the
// first such move (its way is 0 there), then counts from it.
void KeelPageStackBase::moveTo(const QPointF &scenePos)
{
    const QPointF delta = deltaTo(scenePos);
    bool latched = false;
    if (m_back && !m_backLatched) {
        m_backOrigin = alongAxis(delta);
        m_backLatched = latched = true;
    }
    if (m_forward && !m_forwardLatched) {
        m_forwardOrigin = alongAxis(delta);
        m_forwardLatched = latched = true;
    }
    if (latched && delta == m_delta)
        updateDifferences();
    setDelta(delta);
}

void KeelPageStackBase::finish(bool release)
{
    if (!m_pressed)
        return;
    m_pressed = false;
    m_tracking = false;
    m_pointId = -1;
    setKeepMouseGrab(false);
    setKeepTouchGrab(false);
    emit pressedChanged();
    if (release)
        emit released();
    else
        emit canceled();
    m_backLatched = m_forwardLatched = false;
    m_delta = QPointF();
    updateDifferences();
}

void KeelPageStackBase::mouseReleaseEvent(QMouseEvent *event)
{
    if (!m_pressed) {
        event->ignore();
        return;
    }
    setDelta(deltaTo(event->scenePosition()));
    finish(true);
    ungrabMouse();
}

void KeelPageStackBase::mouseUngrabEvent()
{
    finish(false);
}

void KeelPageStackBase::touchEvent(QTouchEvent *event)
{
    if (!m_pressed) {
        event->ignore();
        return;
    }
    for (const QEventPoint &point : event->points()) {
        if (point.id() != m_pointId)
            continue;
        if (point.state() == QEventPoint::Released) {
            setDelta(deltaTo(point.scenePosition()));
            finish(true);
            ungrabTouchPoints();
        } else if (point.state() == QEventPoint::Updated) {
            moveTo(point.scenePosition());
        }
    }
    if (event->type() == QEvent::TouchCancel)
        finish(false);
    event->accept();
}

void KeelPageStackBase::touchUngrabEvent()
{
    finish(false);
}
