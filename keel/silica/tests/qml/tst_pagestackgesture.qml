// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// When the page stack's back swipe takes the pointer, as in Silica: after
// one and a half times the start drag distance along the navigation axis,
// and never once the swipe went across that axis first (the page's list
// scrolls instead).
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
            mousePress(win, 100, 400)
            mouseMove(win, 100 + d + 1, 400, 10)
            verify(!win.pageStack.pressed, "not yet at 1 x startDragDistance")
            mouseMove(win, 100 + Math.floor(d * 1.5), 400, 10)
            verify(!win.pageStack.pressed, "not yet at 1.5 x startDragDistance")
            mouseMove(win, 100 + Math.floor(d * 1.5) + 2, 400, 10)
            verify(win.pageStack.pressed, "past 1.5 x startDragDistance")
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

        // Only the navigation axis takes the later origin.
        function test_origin_latch_keeps_the_cross_axis() {
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 405, 10)
            mouseMove(win, 100 + capture + 10, 410, 10)
            mouseMove(win, 100 + capture + 20, 420, 10)
            compare(win.pageStack._leftFlickDifference, 10)
            compare(win.pageStack._upFlickDifference, 20)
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
            mousePress(win, 100, 300)
            mouseMove(win, 100, 300 + 3 * d, 10)
            verify(!win.pageStack.pressed)
            // Now mostly sideways: the swipe went down first, it stays blocked.
            mouseMove(win, 100 + 10 * d, 300 + 3 * d, 10)
            mouseMove(win, 100 + 20 * d, 300 + 3 * d, 10)
            verify(!win.pageStack.pressed, "blocked for the rest of the press")
            mouseRelease(win, 100 + 20 * d, 300 + 3 * d)
            compare(win.pageStack.depth, 2)
            // The next press starts over.
            mousePress(win, 100, 300)
            mouseMove(win, 100 + 3 * d, 300, 10)
            verify(win.pageStack.pressed, "a new press is not blocked")
        }
    }
}
