// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PageStackBase's API as in Silica: a Silica control, the state PageStack.qml
// keeps on it (busy, depth, transition count, container, page), one change
// signal per flick difference, resolveImportPage() returning a string.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    Component { id: pageComponent; Page { } }
    Component { id: baseComponent; Private.PageStackBase { } }
    Component { id: itemComponent; Item { } }

    // A bare stack with a container and a page (a MouseArea).
    Component {
        id: bareComponent
        Private.PageStackBase {
            property alias page: page
            property var order: []
            anchors.fill: parent
            _currentContainer: container
            currentPage: page
            onPressed: order.push("pressed")
            onPressedChanged: order.push("pressedChanged " + pressed)
            Item { id: container; width: 10; height: 10 }
            MouseArea { id: page; anchors.fill: parent }
        }
    }

    // A stack whose page has two children under the press: the top one
    // hands it on (not accepted), the one below takes it.
    Component {
        id: twoChildComponent
        Private.PageStackBase {
            property alias lower: lower
            property var order: []
            anchors.fill: parent
            _currentContainer: container
            currentPage: page
            onPressed: order.push("pressed")
            onPressedChanged: order.push("pressedChanged " + pressed)
            Item { id: container; width: 10; height: 10 }
            Item {
                id: page
                anchors.fill: parent
                MouseArea { id: lower; anchors.fill: parent }
                MouseArea {
                    anchors.fill: parent
                    onPressed: function(mouse) { mouse.accepted = false }
                }
            }
        }
    }

    Component {
        id: scopeComponent
        FocusScope {
            property alias stack: stack
            property alias inner: inner
            property alias outer: outer
            Private.PageStackBase {
                id: stack
                Item { id: inner; focus: true }
            }
            Item { id: outer; focus: true }
        }
    }

    Component {
        id: highlightComponent
        Private.SilicaMouseArea {
            property alias stack: stack
            highlighted: true
            Private.PageStackBase { id: stack }
        }
    }

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { } }
    }

    SignalSpy { id: spy }
    SignalSpy { id: spy2 }

    TestCase {
        name: "PageStackBase"
        when: windowShown

        function init() {
            Private.Config._keelImmediatePageTransitions = false
            while (win.pageStack.depth > 1)
                win.pageStack.pop(undefined, PageStackAction.Immediate)
            win.pageStack.push(pageComponent, {}, PageStackAction.Immediate)
            spy.clear()
            spy2.clear()
        }

        function cleanup() {
            mouseRelease(win, 0, 0)
            tryCompare(win.pageStack, "busy", false)
        }

        function test_busy_follows_the_transition_count() {
            var stack = createTemporaryObject(baseComponent, root)
            verify(stack)
            spy.target = stack
            spy.signalName = "busyChanged"
            spy2.target = stack
            spy2.signalName = "ongoingTransitionCountChanged"
            verify(spy.valid && spy2.valid)
            compare(stack.busy, false)
            stack._ongoingTransitionCount = 1
            compare(stack.busy, true)
            stack._ongoingTransitionCount = 2
            compare(stack.busy, true)
            stack._ongoingTransitionCount = 0
            compare(stack.busy, false)
            compare(spy2.count, 3, "every count change")
            compare(spy.count, 2, "only when busy flips")
        }

        function test_state_properties_notify() {
            var stack = createTemporaryObject(baseComponent, root)
            var names = ["depthChanged", "currentContainerChanged", "currentPageChanged",
                         "noGrabbingChanged", "horizontalNavigationStyleChanged"]
            for (var i = 0; i < names.length; ++i) {
                spy.target = stack
                spy.signalName = names[i]
                verify(spy.valid, names[i])
            }
            spy.signalName = "depthChanged"
            spy.clear()
            stack.depth = 3
            stack.depth = 3
            compare(spy.count, 1)
            compare(stack._noGrabbing, false)
            spy.signalName = "horizontalNavigationStyleChanged"
            spy.clear()
            stack.navigationStyle = PageNavigation.Vertical
            compare(stack.horizontalNavigationStyle, false)
            compare(spy.count, 1)
        }

        // As in Silica's constructor: back on, forward off, horizontal.
        function test_navigation_defaults() {
            var stack = createTemporaryObject(baseComponent, root)
            compare(stack.backNavigation, true)
            compare(stack.forwardNavigation, false)
            compare(stack.navigationStyle, PageNavigation.Horizontal)
            compare(stack.horizontalNavigationStyle, true)
        }

        // As in Silica: _noGrabbing is writable (the private page stack QML
        // sets it), notifying only on a change.
        function test_no_grabbing_is_writable() {
            var stack = createTemporaryObject(baseComponent, root)
            spy.target = stack
            spy.signalName = "noGrabbingChanged"
            spy.clear()
            stack._noGrabbing = true
            stack._noGrabbing = true
            compare(stack._noGrabbing, true)
            compare(spy.count, 1)
        }

        // With _noGrabbing the capture move already counts (its way is 0)
        // and the pointer is never taken: the page keeps its press.
        function test_no_grabbing_counts_from_the_capture_move() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            stack._noGrabbing = true
            var t = Math.floor(Theme.startDragDistance * 1.5)
            mousePress(stack, 100, 100)
            mouseMove(stack, 100 + t + 1, 100, 10)
            compare(stack._leftFlickDifference, 0)
            mouseMove(stack, 100 + t + 31, 100, 10)
            compare(stack._leftFlickDifference, 30)
            mouseMove(stack, 100 + t + 61, 100, 10)
            verify(stack.page.pressed, "never taken from the page")
            mouseRelease(stack, 100 + t + 61, 100)
            verify(!stack.pressed)
        }

        // As in Silica: with _noGrabbing, a press that did not latch latches
        // on the first move past the capture: pressed(), then pressedChanged().
        function test_no_grabbing_latches_pressed_late() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            stack.backNavigation = false
            var t = Math.floor(Theme.startDragDistance * 1.5)
            compare(stack.handlePress(Qt.point(0, 0)), false, "nowhere to go: no press")
            stack.backNavigation = true
            stack._noGrabbing = true
            stack.handleMove(Qt.point(10, 0))
            verify(!stack.pressed, "not before the capture")
            stack.handleMove(Qt.point(t + 1, 0))
            verify(stack.pressed, "latched on the capture move")
            compare(stack.order.join(","), "pressed,pressedChanged true")
            stack.handleRelease()
        }

        // As in Silica (spec 1, B16 Q1): forward's origin latch moves only
        // x, in the vertical style too. After a sideways capture the first
        // move past it is forward's 0, and only travel after it counts.
        function test_vertical_forward_latches_on_x() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            stack.navigationStyle = PageNavigation.Vertical
            stack.forwardNavigation = true
            var t = Math.floor(Theme.startDragDistance * 1.5)
            verify(stack.handlePress(Qt.point(300, 300)))
            stack.handleMove(Qt.point(300 - t - 1, 300))
            compare(stack._rightFlickDifference, 0, "the capture move")
            stack.handleMove(Qt.point(300 - t - 11, 300))
            compare(stack._rightFlickDifference, 0, "forward's latch move")
            stack.handleMove(Qt.point(300 - t - 41, 300))
            compare(stack._rightFlickDifference, 30, "counted from the latch move's x")
            compare(stack._upFlickDifference, 0)
            compare(stack._downFlickDifference, 0)
            stack.handleRelease()
        }

        // As in Silica (spec 1, B16 Q2): handlePress has no "already
        // pressed" guard; each call emits pressed() and pressedChanged().
        function test_press_again_emits_again() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            verify(stack.handlePress(Qt.point(10, 10)))
            verify(stack.handlePress(Qt.point(10, 10)))
            compare(stack.order.join(","), "pressed,pressedChanged true,pressed,pressedChanged true")
            stack.handleRelease()
            compare(stack.order.join(","),
                    "pressed,pressedChanged true,pressed,pressedChanged true,pressedChanged false")
        }

        // As in Silica: a press again moves the origin but keeps the capture
        // (only the reset clears it): the next move takes over at once and
        // is back's 0, travel after it counts.
        function test_press_again_keeps_the_capture() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            var t = Math.floor(Theme.startDragDistance * 1.5)
            verify(stack.handlePress(Qt.point(0, 0)))
            stack.handleMove(Qt.point(t + 1, 0))
            verify(stack.handlePress(Qt.point(t + 1, 0)))
            stack.handleMove(Qt.point(t + 11, 0))
            compare(stack._leftFlickDifference, 0, "back's latch move")
            stack.handleMove(Qt.point(t + 31, 0))
            compare(stack._leftFlickDifference, 20, "still captured, from the latch move")
            stack.handleRelease()
        }

        // As in Silica: one press runs handlePress once for every child it
        // is offered to (here two: the top one hands it on).
        function test_press_runs_per_child_offered() {
            var stack = createTemporaryObject(twoChildComponent, win.contentItem)
            mousePress(stack, 100, 100)
            verify(stack.lower.pressed, "the lower child took the press")
            compare(stack.order.join(","), "pressed,pressedChanged true,pressed,pressedChanged true")
            mouseRelease(stack, 100, 100)
            verify(!stack.pressed)
        }

        // A deleted page reads as null.
        function test_current_page_is_a_weak_pointer() {
            var stack = createTemporaryObject(baseComponent, root)
            var page = itemComponent.createObject(root)
            var container = itemComponent.createObject(root)
            stack.currentPage = page
            stack._currentContainer = container
            compare(stack.currentPage, page)
            compare(stack._currentContainer, container)
            page.destroy()
            container.destroy()
            wait(0)
            compare(stack.currentPage, null)
            compare(stack._currentContainer, null)
        }

        // Each flick difference has its own change signal: a back swipe
        // changes only the back one.
        function test_per_direction_flick_signals() {
            var stack = win.pageStack
            spy.target = stack
            spy.signalName = "backFlickDifferenceChanged"
            spy2.target = stack
            spy2.signalName = "forwardFlickDifferenceChanged"
            verify(spy.valid, "backFlickDifferenceChanged")
            verify(spy2.valid, "forwardFlickDifferenceChanged")
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 400, 10)
            mouseMove(win, 100 + capture + 10, 400, 10)
            mouseMove(win, 100 + capture + 40, 400, 10)
            compare(stack._leftFlickDifference, 30)
            verify(spy.count >= 1)
            compare(spy2.count, 0, "forward did not change")
            mouseRelease(win, 100 + capture + 40, 400)
        }

        function test_resolve_import_page_returns_a_string() {
            var url = win.pageStack.resolveImportPage("Sailfish.Silica.Page")
            compare(typeof url, "string")
            verify(url.indexOf("file://") === 0, url)
            verify(url.indexOf("Sailfish/Silica/Page.qml") > 0, url)
            var missing = win.pageStack.resolveImportPage("No.Such.Thing")
            compare(typeof missing, "string")
            compare(missing, "No.Such.Thing")
        }

        // As every Silica control: a focus scope, and `highlighted` does not
        // follow an ancestor until reset.
        function test_is_a_focus_scope() {
            var o = createTemporaryObject(scopeComponent, root)
            verify(o.inner.focus, "focus kept inside the stack's scope")
            verify(o.outer.focus)
        }

        function test_highlighted_starts_explicit() {
            var o = createTemporaryObject(highlightComponent, root)
            compare(o.stack.highlighted, false)
            o.stack.highlighted = undefined
            compare(o.stack.highlighted, true, "follows once reset")
        }
    }
}
