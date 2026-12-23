// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PageStackBase (Sailfish.Silica.private 1.0): the native base of Silica's
// BSD PageStack.qml, the item that turns a swipe into a page turn.
// Clean-room, from Keel's Silica specification (page stack).
//
// A Silica control (SilicaControlBase, silicaitems.h): `palette`,
// `highlighted` (set to false until reset) and the focus scope come from
// the control base.
//
//   pressed                    read-only; pressed() / released() / canceled()
//   busy                       read-only: _ongoingTransitionCount > 0
//   depth                      PageStack.js keeps it
//   _ongoingTransitionCount    PageStack.qml counts its running transitions
//   _currentContainer          the current page's container
//   currentPage                the current page
//   _noGrabbing                the gesture runs without taking the pointer
//   backNavigation, forwardNavigation
//   navigationStyle            PageNavigation.Style: Horizontal 0 / Vertical 1
//                              (pagenavigation.h)
//   horizontalNavigationStyle  read-only
//   _leftFlickDifference       backFlickDifferenceChanged
//   _rightFlickDifference      forwardFlickDifferenceChanged
//   _upFlickDifference         upFlickDifferenceChanged
//   _downFlickDifference       downFlickDifferenceChanged
//   resolveImportPage(page)    "Sailfish.Contacts.ContactCardPage" -> the file
//                              in the QML import path (a string)
//
// Each flick difference has its own change signal, emitted only when its
// value changes. `busy` changes only when the count goes from 0 or to 0.
// A deleted container or page reads as null.
//
// The gesture, from the pointer events of the item's children (pages) and
// its own, each point first taken into the current page: its scene position
// mapped into the item, plus the current container's position, mapped into
// the current page (so it follows the page's orientation, and the drag
// does not move the frame it is measured in). Without a container and a
// page there is no gesture.
//
// - Press: the press point becomes the origin. When the page can navigate
//   (or _noGrabbing) and no other item holds the pointer, `pressed` becomes
//   true: pressed(), then pressedChanged().
// - Moves: one and a half times the start drag distance along the
//   navigation axis, in a direction the page can go (horizontal: right is
//   back, left is forward; vertical: both ways are back), takes the pointer
//   over (the child that had it is cancelled). In the horizontal style a
//   drag that far across the axis first leaves the rest of the press to the
//   view below (a list scrolls). Every move towards a direction the page
//   cannot go moves the origin to the pointer. In the vertical style a
//   forward swipe (left) takes over sideways. Another item that takes the
//   pointer and keeps
//   it (a Flickable dragging, MouseArea.preventStealing) cancels the press.
// - After the take-over the flick differences follow the pointer, each
//   direction from where the pointer is on the first move after the
//   take-over move, along the navigation axis:
//     _leftFlickDifference   right of it, back, horizontal style only
//     _rightFlickDifference  left of it, forward, both styles
//     _upFlickDifference     below it, back, vertical style only
//     _downFlickDifference   above it, back, vertical style only
// - Release: pressedChanged(), then released() with the distances still
//   set; a cancel: pressedChanged(), then canceled(). The distances return
//   to 0 afterwards.
//
// Mouse and touch alike: on a phone the pages' flickables get touch events,
// and the item takes over the touch point itself (grabbing "the mouse"
// there took nothing, so the drag never ended and the page stack stayed
// half dragged).
#ifndef KEEL_PAGESTACKGESTURE_H
#define KEEL_PAGESTACKGESTURE_H

#include "pagenavigation.h"
#include "silicaitems.h"

#include <QPointF>
#include <QPointer>
#include <QString>

class QEventPoint;
class QPointerEvent;

// PageNavigation's enums for this module's tools (the type of
// navigationStyle below); Sailfish.Silica exports the name.
struct KeelPageNavigationPrivateForeign
{
    Q_GADGET
    QML_FOREIGN(KeelPageNavigation)
    QML_ANONYMOUS
};

class KeelPageStackBase : public KeelSilicaControl
{
    Q_OBJECT
    QML_NAMED_ELEMENT(PageStackBase)
    Q_PROPERTY(bool pressed READ isPressed NOTIFY pressedChanged)
    Q_PROPERTY(bool busy READ isBusy NOTIFY busyChanged)
    Q_PROPERTY(int depth READ depth WRITE setDepth NOTIFY depthChanged)
    Q_PROPERTY(bool backNavigation READ backNavigation WRITE setBackNavigation NOTIFY backNavigationChanged)
    Q_PROPERTY(bool forwardNavigation READ forwardNavigation WRITE setForwardNavigation NOTIFY forwardNavigationChanged)
    Q_PROPERTY(bool horizontalNavigationStyle READ horizontalNavigationStyle NOTIFY horizontalNavigationStyleChanged)
    Q_PROPERTY(KeelPageNavigation::Style navigationStyle READ navigationStyle WRITE setNavigationStyle NOTIFY navigationStyleChanged)
    Q_PROPERTY(qreal _leftFlickDifference READ leftDifference NOTIFY backFlickDifferenceChanged)
    Q_PROPERTY(qreal _rightFlickDifference READ rightDifference NOTIFY forwardFlickDifferenceChanged)
    Q_PROPERTY(qreal _upFlickDifference READ upDifference NOTIFY upFlickDifferenceChanged)
    Q_PROPERTY(qreal _downFlickDifference READ downDifference NOTIFY downFlickDifferenceChanged)
    Q_PROPERTY(int _ongoingTransitionCount READ ongoingTransitionCount WRITE setOngoingTransitionCount
                       NOTIFY ongoingTransitionCountChanged)
    Q_PROPERTY(QQuickItem *_currentContainer READ currentContainer WRITE setCurrentContainer
                       NOTIFY currentContainerChanged)
    Q_PROPERTY(QQuickItem *currentPage READ currentPage WRITE setCurrentPage NOTIFY currentPageChanged)
    Q_PROPERTY(bool _noGrabbing READ noGrabbing WRITE setNoGrabbing NOTIFY noGrabbingChanged)

public:
    explicit KeelPageStackBase(QQuickItem *parent = nullptr);

    bool isPressed() const { return m_pressed; }
    bool isBusy() const { return m_transitionCount > 0; }
    int depth() const { return m_depth; }
    void setDepth(int depth);
    bool backNavigation() const { return m_back; }
    void setBackNavigation(bool b);
    bool forwardNavigation() const { return m_forward; }
    void setForwardNavigation(bool f);
    KeelPageNavigation::Style navigationStyle() const { return m_style; }
    void setNavigationStyle(KeelPageNavigation::Style style);
    bool horizontalNavigationStyle() const { return m_style == KeelPageNavigation::Horizontal; }
    qreal leftDifference() const { return m_left; }
    qreal rightDifference() const { return m_right; }
    qreal upDifference() const { return m_up; }
    qreal downDifference() const { return m_down; }
    int ongoingTransitionCount() const { return m_transitionCount; }
    void setOngoingTransitionCount(int count);
    QQuickItem *currentContainer() const { return m_container.data(); }
    void setCurrentContainer(QQuickItem *container);
    QQuickItem *currentPage() const { return m_page.data(); }
    void setCurrentPage(QQuickItem *page);
    bool noGrabbing() const { return m_noGrabbing; }
    void setNoGrabbing(bool noGrabbing);

    // The pointer in the current page's coordinates.
    Q_INVOKABLE bool handlePress(const QPointF &pos);
    Q_INVOKABLE bool handleMove(const QPointF &pos);
    Q_INVOKABLE void handleRelease();
    Q_INVOKABLE QString resolveImportPage(const QString &page) const;
    Q_INVOKABLE void _grabMouse();

signals:
    void busyChanged();
    void depthChanged();
    void backFlickDifferenceChanged();
    void forwardFlickDifferenceChanged();
    void upFlickDifferenceChanged();
    void downFlickDifferenceChanged();
    void ongoingTransitionCountChanged();
    void backNavigationChanged();
    void forwardNavigationChanged();
    void horizontalNavigationStyleChanged();
    void navigationStyleChanged();
    void currentContainerChanged();
    void currentPageChanged();
    void pressedChanged();
    void noGrabbingChanged();
    void pressed();
    void released();
    void canceled();

protected:
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    void touchEvent(QTouchEvent *event) override;
    void touchUngrabEvent() override;

private:
    // Map the point and run handlePress / handleMove for it (handleRelease
    // at once, unmapped); false when there is no gesture (no container or
    // page).
    bool dispatch(QPointerEvent *event, const QEventPoint &point, QEvent::Type type, bool *result);
    bool mapPointer(const QPointF &scenePos, QPointF *pos) const;
    bool grabConflict() const;
    // 1.5 x Theme.startDragDistance, floored: when the swipe takes over.
    qreal captureThreshold() const;
    void beginPress(const QPointerEvent *event);
    void reset();
    void setDelta(const QPointF &delta);
    // Recompute the four flick differences; each emits its own signal
    // when it changed.
    void updateDifferences();
    // The pointer's way along the navigation axis only.
    QPointF alongAxis(const QPointF &delta) const
    {
        return horizontalNavigationStyle() ? QPointF(delta.x(), 0) : QPointF(0, delta.y());
    }
    // The way for each direction: along the navigation axis it counts from
    // that direction's origin, and is 0 until the origin is set.
    // As in Silica: forward is a sideways flick in both styles, its origin
    // moves only along x (back's follows the style: x, or y for up/down).
    static QPointF alongX(const QPointF &delta) { return QPointF(delta.x(), 0); }
    QPointF backDelta() const { return m_delta - (m_backLatched ? m_backOrigin : alongAxis(m_delta)); }
    QPointF forwardDelta() const { return m_delta - (m_forwardLatched ? m_forwardOrigin : alongX(m_delta)); }

    QPointF m_origin; // the press point, or where a drag the page cannot go moved it
    QPointF m_delta;  // from the origin, after the take-over
    qreal m_threshold = -1; // captureThreshold(), read at the press (-1: not yet)
    // As in Silica: the origin of each direction along its axis (back: the
    // navigation axis, forward: x) is where the pointer is on the first move
    // after the capture move.
    QPointF m_backOrigin;
    QPointF m_forwardOrigin;
    bool m_backLatched = false;
    bool m_forwardLatched = false;
    // The event being dispatched, for the grab.
    QPointerEvent *m_event = nullptr;
    const QEventPoint *m_point = nullptr;
    int m_pointId = -1;
    // The press event being delivered (its time stamp), until reset().
    quint64 m_pressStamp = 0;
    bool m_pressSeen = false;
    bool m_pressed = false;
    bool m_captured = false;
    bool m_grabbing = false;
    bool m_blocked = false; // went across the axis first: until the next press
    bool m_back = true; // as in Silica: back on, forward off
    bool m_forward = false;
    bool m_noGrabbing = false;
    KeelPageNavigation::Style m_style = KeelPageNavigation::Horizontal;
    int m_depth = 0;
    int m_transitionCount = 0;
    qreal m_left = 0;
    qreal m_right = 0;
    qreal m_up = 0;
    qreal m_down = 0;
    QPointer<QQuickItem> m_container;
    QPointer<QQuickItem> m_page;
};

#endif // KEEL_PAGESTACKGESTURE_H
