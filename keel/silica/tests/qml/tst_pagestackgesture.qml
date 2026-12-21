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

        // The page follows the pointer only from where the swipe took it:
        // the way to the capture point does not move the page.
        function test_page_follows_only_the_way_after_capture() {
            var d = Theme.startDragDistance
            var capture = Math.floor(d * 1.5) + 2
            mousePress(win, 100, 400)
            mouseMove(win, 100 + capture, 400, 10)
            verify(win.pageStack.pressed, "captured")
            compare(win.pageStack._leftFlickDifference, 0)
            mouseMove(win, 100 + capture + 40, 400, 10)
            compare(win.pageStack._leftFlickDifference, 40)
            // Back past the capture point: no travel the other way.
            mouseMove(win, 100 + capture - 10, 400, 10)
            compare(win.pageStack._leftFlickDifference, 0)
            mouseRelease(win, 100 + capture - 10, 400)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, 2, "a swipe that went back is no back navigation")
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
