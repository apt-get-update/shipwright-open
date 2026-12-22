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
//   _noGrabbing                read-only
//   backNavigation, forwardNavigation
//   navigationStyle            PageNavigation.Horizontal 0 / Vertical 1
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
// The gesture: the item watches the pointer events of its children
// (pages). A drag that passes one and a half times the start drag distance
// along the navigation axis, in a direction the current page can navigate
// (to the right or down: back; to the left: forward), is taken over:
// `pressed` becomes true and pressed() is emitted, the child that had the
// press is cancelled, and the distances follow the pointer:
// _leftFlickDifference is how far right of the origin it is,
// _rightFlickDifference how far left, _upFlickDifference how far below,
// _downFlickDifference how far above (in the current page's coordinates,
// so they follow the page orientation). On release released() is emitted
// with the distances still set; they return to 0 afterwards. A child that
// keeps its grab (MouseArea.preventStealing) is not interrupted. Mouse and
// touch alike: on a phone the pages' flickables get touch events, and the
// item takes over the touch point itself (grabbing "the mouse" there took
// nothing, so the drag never ended and the page stack stayed half dragged).
#ifndef KEEL_PAGESTACKGESTURE_H
#define KEEL_PAGESTACKGESTURE_H

#include "silicaitems.h"

#include <QPointF>
#include <QPointer>
#include <QString>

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
    Q_PROPERTY(int navigationStyle READ navigationStyle WRITE setNavigationStyle NOTIFY navigationStyleChanged)
    Q_PROPERTY(qreal _leftFlickDifference READ leftDifference NOTIFY backFlickDifferenceChanged)
    Q_PROPERTY(qreal _rightFlickDifference READ rightDifference NOTIFY forwardFlickDifferenceChanged)
    Q_PROPERTY(qreal _upFlickDifference READ upDifference NOTIFY upFlickDifferenceChanged)
    Q_PROPERTY(qreal _downFlickDifference READ downDifference NOTIFY downFlickDifferenceChanged)
    Q_PROPERTY(int _ongoingTransitionCount READ ongoingTransitionCount WRITE setOngoingTransitionCount
                       NOTIFY ongoingTransitionCountChanged)
    Q_PROPERTY(QQuickItem *_currentContainer READ currentContainer WRITE setCurrentContainer
                       NOTIFY currentContainerChanged)
    Q_PROPERTY(QQuickItem *currentPage READ currentPage WRITE setCurrentPage NOTIFY currentPageChanged)
    Q_PROPERTY(bool _noGrabbing READ noGrabbing NOTIFY noGrabbingChanged)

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
    int navigationStyle() const { return m_style; }
    void setNavigationStyle(int style);
    bool horizontalNavigationStyle() const { return m_style == 0; }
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

    Q_INVOKABLE QString resolveImportPage(const QString &page) const;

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
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    void touchEvent(QTouchEvent *event) override;
    void touchUngrabEvent() override;

private:
    QPointF deltaTo(const QPointF &scenePos) const;
    bool wantsDrag(const QPointF &delta);
    void setDelta(const QPointF &delta);
    // Recompute the four flick differences; each emits its own signal
    // when it changed.
    void updateDifferences();
    void moveTo(const QPointF &scenePos);
    void finish(bool release);
    // The pointer's way along the navigation axis only.
    QPointF alongAxis(const QPointF &delta) const
    {
        return horizontalNavigationStyle() ? QPointF(delta.x(), 0) : QPointF(0, delta.y());
    }
    // The way for each direction: along the navigation axis it counts from
    // that direction's origin, and is 0 until the origin is set.
    QPointF backDelta() const { return m_delta - (m_backLatched ? m_backOrigin : alongAxis(m_delta)); }
    QPointF forwardDelta() const { return m_delta - (m_forwardLatched ? m_forwardOrigin : alongAxis(m_delta)); }

    QPointF m_pressScenePos;
    int m_pointId = -1;
    QPointF m_delta; // from the press
    // As in Silica: the origin of each direction along the navigation axis
    // is where the pointer is on the first move after the capture move.
    QPointF m_backOrigin;
    QPointF m_forwardOrigin;
    bool m_backLatched = false;
    bool m_forwardLatched = false;
    bool m_tracking = false;
    bool m_pressed = false;
    bool m_back = false;
    bool m_forward = false;
    bool m_noGrabbing = false;
    int m_style = 0;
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
