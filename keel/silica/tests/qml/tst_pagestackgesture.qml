// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// When the page stack's back swipe takes the pointer, as in Silica: after
// one and a half times the start drag distance along the navigation axis,
// and never once the swipe went across that axis first (the page's list
// scrolls instead). `pressed` is latched at the press; the take-over shows
// as the page losing its press.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    Component { id: pageComponent; Page { } }
    Component { id: verticalPageComponent; Page { navigationStyle: PageNavigation.Vertical } }
    Component { id: forwardOnlyComponent; Page { forwardNavigation: true } }
    Component { id: blockedDialogComponent; Dialog { canAccept: false } }

    // A bare PageStackBase whose page is not inside its container: the
    // container's position counts on its own.
    Component {
        id: bareComponent
        Private.PageStackBase {
            property alias container: container
            property alias page: page
            anchors.fill: parent
            backNavigation: true
            _currentContainer: container
            currentPage: page
            Item { id: container; width: 10; height: 10 }
            MouseArea { id: page; anchors.fill: parent }
        }
    }

    // A stack over a MouseArea; its page takes no press.
    Component {
        id: overComponent
        Item {
            property alias under: under
            property alias stack: stack
            anchors.fill: parent
            MouseArea { id: under; anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            Private.PageStackBase {
                id: stack
                anchors.fill: parent
                backNavigation: false
                _currentContainer: container
                currentPage: page
                Item { id: container; width: 10; height: 10 }
                Item { id: page; anchors.fill: parent }
            }
        }
    }

    SignalSpy { id: spy }

    property var order: []
    property real leftAtRelease: -1
    Connections {
        target: win.pageStack
        function onReleased() { leftAtRelease = win.pageStack._leftFlickDifference }
        function onPressed() { order.push("pressed") }
        function onPressedChanged() { order.push("pressedChanged " + win.pageStack.pressed) }
    }

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { } }
    }

    TestCase {
        name: "PageStackGesture"
        when: windowShown

        function init() {
            Private.Config._keelImmediatePageTransitions = false
            while (win.pageStack.depth > 1)
                win.pageStack.pop(undefined, PageStackAction.Immediate)
            win.pageStack.push(pageComponent, {}, PageStackAction.Immediate)
        }

        function cleanup() {
            mouseRelease(win, 0, 0)
            tryCompare(win.pageStack, "busy", false)
        }

        function test_capture_after_one_and_a_half_drag_distances() {
            var d = Theme.startDragDistance
            verify(d > 2)
            var page = win.pageStack.currentPage
            mousePress(win, 100, 400)
            verify(page.pressed, "the page has the press")
            mouseMove(win, 100 + d + 1, 400, 10)
            verify(page.pressed, "not yet at 1 x startDragDistance")
            mouseMove(win, 100 + Math.floor(d * 1.5), 400, 10)
            verify(page.pressed, "not yet at 1.5 x startDragDistance")
            mouseMove(win, 100 + Math.floor(d * 1.5) + 2, 400, 10)
            verify(page.pressed, "the capture move stays the page's")
            mouseMove(win, 100 + Math.floor(d * 1.5) + 4, 400, 10)
            verify(!page.pressed, "past 1.5 x startDragDistance: taken over on the next move")
            verify(win.pageStack.pressed)
        }

        // As in Silica: the capture move does not take the pointer (the
        // page still gets it and nothing moves); the move after takes it.
        function test_capture_move_leaves_the_pointer_to_the_child() {
            var capture = Math.floor(Theme.startDragDistance * 1.5) + 2
            var page = win.pageStack.currentPage
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 400, 10)
            verify(page.pressed, "capture move: the page keeps the pointer")
            compare(page.mouseX, 100 + capture, "the page got the capture move")
            compare(win.pageStack._leftFlickDifference, 0)
            mouseMove(win, 100 + capture + 10, 400, 10)
            verify(!page.pressed, "taken over on the move after")
            compare(page.mouseX, 100 + capture, "the page did not get that move")
        }

        // As in Silica: `pressed` is latched at the press when the page can
        // navigate, before any drag; a tap releases it.
        function test_pressed_latches_at_press() {
            spy.target = win.pageStack
            spy.signalName = "released"
            spy.clear()
            mousePress(win, 100, 400)
            verify(win.pageStack.pressed, "pressed at the press")
            mouseRelease(win, 100, 400)
            verify(!win.pageStack.pressed)
            compare(spy.count, 1, "released()")
            compare(win.pageStack.depth, 2)
            // Nowhere to go: no press.
            win.pageStack.pop(undefined, PageStackAction.Immediate)
            verify(!win.pageStack.backNavigation && !win.pageStack.forwardNavigation)
            mousePress(win, 100, 400)
            verify(!win.pageStack.pressed, "no navigation, no press")
            mouseRelease(win, 100, 400)
        }

        // pressed(), then pressedChanged().
        function test_press_signal_order() {
            order = []
            var d = Theme.startDragDistance
            mousePress(win, 100, 400)
            mouseMove(win, 100 + 3 * d, 400, 10)
            mouseRelease(win, 100 + 3 * d, 400)
            compare(order.slice(0, 3).join(","), "pressed,pressedChanged true,pressedChanged false")
        }

        // A drag towards a direction the page cannot go (no forward here)
        // moves the origin along: the turn back counts from there.
        function test_disabled_direction_moves_the_origin() {
            verify(win.pageStack.backNavigation && !win.pageStack.forwardNavigation)
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            var page = win.pageStack.currentPage
            mousePress(win, 300, 400)
            mouseMove(win, 300 - 2 * d, 400, 10) // past the threshold, forward: origin here
            verify(page.pressed)
            mouseMove(win, 300 - 2 * d + capture, 400, 10)
            mouseMove(win, 300 - 2 * d + capture + 10, 400, 10)
            verify(!page.pressed, "taken over, counted from the turning point")
            mouseMove(win, 300 - 2 * d + capture + 30, 400, 10)
            compare(win.pageStack._leftFlickDifference, 20)
        }

        // The current container's position is added before the point is
        // taken into the current page.
        function test_container_position_counts() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            verify(stack)
            mousePress(stack, 100, 100)
            verify(stack.pressed)
            stack.container.x = 60
            mouseMove(stack, 100, 100, 10) // 60 along: captured
            stack.container.x = 70
            mouseMove(stack, 100, 100, 10) // taken over; the origin
            verify(!stack.page.pressed, "taken over")
            stack.container.x = 100
            mouseMove(stack, 100, 100, 10)
            compare(stack._leftFlickDifference, 30)
            mouseRelease(stack, 100, 100)
            verify(!stack.pressed)
        }

        // handlePress/handleMove/handleRelease take points in the page.
        function test_handlers_are_invokable() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            spy.target = stack
            spy.signalName = "released"
            spy.clear()
            compare(stack.handlePress(Qt.point(0, 0)), true)
            verify(stack.pressed)
            stack.handleMove(Qt.point(50, 0))
            stack.handleMove(Qt.point(60, 0))
            stack.handleMove(Qt.point(90, 0))
            compare(stack._leftFlickDifference, 30)
            stack.handleRelease()
            verify(!stack.pressed)
            compare(spy.count, 1)
            compare(stack._leftFlickDifference, 0)
        }

        // The page follows the pointer only from the first move after the one
        // where the swipe took it: neither of those two moves the page.
        function test_page_follows_only_the_way_after_capture() {
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 400, 10)
            verify(win.pageStack.pressed, "captured")
            compare(win.pageStack._leftFlickDifference, 0)
            mouseMove(win, 100 + capture + 40, 400, 10)
            compare(win.pageStack._leftFlickDifference, 0, "the move after capture sets the origin")
            mouseMove(win, 100 + capture + 70, 400, 10)
            compare(win.pageStack._leftFlickDifference, 30)
            // Back past that origin: no travel the other way.
            mouseMove(win, 100 + capture + 30, 400, 10)
            compare(win.pageStack._leftFlickDifference, 0)
            mouseRelease(win, 100 + capture + 30, 400)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, 2, "a swipe that went back is no back navigation")
        }

        // A forward flick with no attached or pending page: the page below
        // never peeks in from the right.
        function test_forward_flick_does_not_peek_the_page_below() {
            win.pageStack.push(forwardOnlyComponent, {}, PageStackAction.Immediate)
            var below = win.pageStack.previousPage()
            mousePress(win, 500, 400)
            for (var x = 480; x >= 100; x -= 20)
                mouseMove(win, x, 400, 10)
            verify(win.pageStack._rightFlickDifference > win.pageStack._flickThreshold, "forward flick past the threshold")
            verify(!below.visible, "no peek at the page below on a forward flick")
            mouseRelease(win, 100, 400)
        }

        // A forward flick past the threshold that opens no page (a dialog
        // that cannot accept) slides the page back, the page below unseen.
        function test_forward_flick_that_opens_no_page_snaps_back() {
            win.pageStack.push(blockedDialogComponent, {}, PageStackAction.Immediate)
            var below = win.pageStack.previousPage()
            var page = win.pageStack.currentPage
            var depth = win.pageStack.depth
            mousePress(win, 500, 400)
            for (var x = 480; x >= 100; x -= 20)
                mouseMove(win, x, 400, 10)
            verify(win.pageStack._rightFlickDifference > win.pageStack._flickThreshold, "forward flick past the threshold")
            var container = page.__stack_container
            verify(container.dragOffset !== undefined && container.dragOffset !== 0, "the page follows the flick")
            verify(!below.visible, "no peek at the page below")
            mouseRelease(win, 100, 400)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, depth, "no page opened")
            compare(win.pageStack.currentPage, page)
            tryCompare(container, "dragOffset", 0, 2000, "the page slides back")
            verify(!below.visible, "the page below stays hidden")
        }

        // Only the navigation axis takes the later origin; the other
        // style's pair stays 0 (Silica gates it by navigationStyle).
        function test_origin_latch_keeps_the_cross_axis() {
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 405, 10)
            mouseMove(win, 100 + capture + 10, 410, 10)
            mouseMove(win, 100 + capture + 20, 420, 10)
            compare(win.pageStack._leftFlickDifference, 10)
            compare(win.pageStack._upFlickDifference, 0, "horizontal style: no up")
            compare(win.pageStack._downFlickDifference, 0)
        }

        // Vertical style: no back flick sideways.
        function test_vertical_style_zeroes_the_back_flick() {
            win.pageStack.push(verticalPageComponent, {}, PageStackAction.Immediate)
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 200, 400)
            mouseMove(win, 205, 400 + capture, 10)
            mouseMove(win, 210, 400 + capture + 10, 10)
            mouseMove(win, 240, 400 + capture + 30, 10)
            compare(win.pageStack._upFlickDifference, 20)
            compare(win.pageStack._leftFlickDifference, 0, "vertical style: no left")
        }

        // Vertical style, a page with back but no forward navigation: a
        // flick down the stack (the pointer moving up) goes back too.
        function test_vertical_style_down_flick_goes_back() {
            win.pageStack.push(verticalPageComponent, {}, PageStackAction.Immediate)
            compare(win.pageStack.depth, 3)
            verify(!win.pageStack.forwardNavigation)
            verify(win.pageStack.backNavigation)
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 270, 700)
            mouseMove(win, 270, 700 - capture, 10)
            verify(win.pageStack.pressed, "captured")
            mouseMove(win, 270, 700 - capture - 10, 10)
            for (var i = 1; i <= 10; ++i)
                mouseMove(win, 270, 700 - capture - 10 - 30 * i, 10)
            compare(win.pageStack._downFlickDifference, 300)
            compare(win.pageStack._upFlickDifference, 0)
            mouseRelease(win, 270, 700 - capture - 310)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, 2, "the down flick went back")
        }

        function test_vertical_swipe_blocks_the_back_swipe() {
            var d = Theme.startDragDistance
            var page = win.pageStack.currentPage
            mousePress(win, 100, 300)
            mouseMove(win, 100, 300 + 3 * d, 10)
            verify(page.pressed, "not taken over")
            // Now mostly sideways: the swipe went down first, it stays blocked.
            mouseMove(win, 100 + 10 * d, 300 + 3 * d, 10)
            mouseMove(win, 100 + 20 * d, 300 + 3 * d, 10)
            verify(page.pressed, "blocked for the rest of the press")
            compare(win.pageStack._leftFlickDifference, 0)
            mouseRelease(win, 100 + 20 * d, 300 + 3 * d)
            compare(win.pageStack.depth, 2)
            // The next press starts over.
            mousePress(win, 100, 300)
            mouseMove(win, 100 + 3 * d, 300, 10)
            mouseMove(win, 100 + 3 * d + 10, 300, 10)
            verify(!page.pressed, "a new press is not blocked")
        }

        // As in Silica: before the take-over, every move towards a
        // direction the page cannot go (here forward, the pointer moving
        // left) moves the origin to the pointer, however short, on both
        // axes. 1 px left with T down rebases, so the next move is not
        // across the axis from there (it was from the press) and takes over.
        function test_disabled_direction_reset_has_no_threshold() {
            verify(win.pageStack.backNavigation && !win.pageStack.forwardNavigation)
            var t = Math.floor(Theme.startDragDistance * 1.5)
            var page = win.pageStack.currentPage
            mousePress(win, 300, 400)
            mouseMove(win, 299, 400 + t, 10)
            mouseMove(win, 299 + t + 1, 400 + t + 5, 10)
            mouseMove(win, 299 + t + 11, 400 + t + 5, 10)
            verify(!page.pressed, "taken over, counted from the rebased origin")
            mouseMove(win, 299 + t + 41, 400 + t + 5, 10)
            compare(win.pageStack._leftFlickDifference, 30)
        }

        // Vertical style has no block across its axis: far sideways first,
        // the swipe still takes over once it goes far enough down.
        function test_vertical_style_has_no_cross_block() {
            var stack = createTemporaryObject(bareComponent, win.contentItem,
                                              { navigationStyle: PageNavigation.Vertical })
            var t = Math.floor(Theme.startDragDistance * 1.5)
            stack.handlePress(Qt.point(0, 0))
            stack.handleMove(Qt.point(t + 5, 0))
            stack.handleMove(Qt.point(t + 5, t + 6))
            stack.handleMove(Qt.point(t + 5, t + 16))
            stack.handleMove(Qt.point(t + 5, t + 46))
            compare(stack._upFlickDifference, 30)
            stack.handleRelease()
        }

        // Vertical style with forward navigation: a swipe left past the
        // threshold takes over sideways (a forward flick).
        function test_vertical_style_forward_captures_sideways() {
            var stack = createTemporaryObject(bareComponent, win.contentItem,
                                              { navigationStyle: PageNavigation.Vertical,
                                                forwardNavigation: true })
            var t = Math.floor(Theme.startDragDistance * 1.5)
            stack.handlePress(Qt.point(0, 0))
            stack.handleMove(Qt.point(-(t + 1), 0))
            stack.handleMove(Qt.point(-(t + 11), 0))
            stack.handleMove(Qt.point(-(t + 41), 0))
            verify(stack._rightFlickDifference > 0, "forward flick")
            compare(stack._upFlickDifference, 0)
            compare(stack._downFlickDifference, 0)
            stack.handleRelease()
        }

        // As in Silica: the release point does not move the page; the
        // distances at released() are those of the last move.
        function test_release_point_does_not_move_the_page() {
            var capture = Math.floor(Theme.startDragDistance * 1.5) + 2
            leftAtRelease = -1
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 400, 10)
            mouseMove(win, 100 + capture + 10, 400, 10)
            mouseMove(win, 100 + capture + 40, 400, 10)
            compare(win.pageStack._leftFlickDifference, 30)
            mouseRelease(win, 100 + capture + 90, 400, Qt.LeftButton, Qt.NoModifier, 10)
            compare(leftAtRelease, 30)
        }

        // As in Silica: a release needs no container or page.
        function test_release_without_a_page() {
            var stack = createTemporaryObject(bareComponent, win.contentItem)
            mousePress(stack, 100, 100)
            verify(stack.pressed)
            stack.currentPage = null
            mouseRelease(stack, 100, 100)
            verify(!stack.pressed, "released")
        }

        // As in Silica: the item keeps a press no child took, even one
        // that did not latch `pressed`; the left button only.
        function test_own_press_stays_accepted() {
            var o = createTemporaryObject(overComponent, win.contentItem)
            mousePress(o.stack, 100, 100)
            verify(!o.stack.pressed, "nowhere to go: not pressed")
            verify(!o.under.pressed, "the press stayed the stack's")
            mouseRelease(o.stack, 100, 100)
            mousePress(o.stack, 100, 100, Qt.RightButton)
            verify(o.under.pressed, "not the right button")
            mouseRelease(o.stack, 100, 100, Qt.RightButton)
        }
    }
}
