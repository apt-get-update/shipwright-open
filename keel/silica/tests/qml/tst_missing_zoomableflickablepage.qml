// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ZoomableFlickable (Sailfish.Silica.private) on a page: which swipes go to
// the page stack's back navigation, with and without the `page` property
// that links the two.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    Component {
        id: viewerPage
        Page {
            property alias view: view
            ZoomableFlickable {
                id: view
                anchors.fill: parent
                implicitContentWidth: 1080
                implicitContentHeight: 960
            }
        }
    }
    Component {
        id: linkedViewerPage
        Page {
            id: viewer
            property alias view: view
            ZoomableFlickable {
                id: view
                property Item page: viewer
                anchors.fill: parent
                implicitContentWidth: 1080
                implicitContentHeight: 960
            }
        }
    }

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page {} }
    }

    TestCase {
        name: "MissingZoomableFlickablePage"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            tryVerify(function() { return win.pageStack.currentPage && !win.pageStack.busy })
            win.pageStack.pop(null, PageStackAction.Immediate)
            compare(win.pageStack.depth, 1)
        }

        function test_swipe_right_data() {
            var rows = []
            for (var linked = 0; linked < 2; ++linked) {
                var name = linked ? "linked, " : "not linked, "
                rows.push({ "tag": name + "fitted", "linked": linked, "contentX": -1, "back": true })
                rows.push({ "tag": name + "zoomed, at the left edge", "linked": linked, "contentX": 0, "back": true })
                rows.push({ "tag": name + "zoomed, in the middle", "linked": linked, "contentX": 400, "back": false })
            }
            return rows
        }
        function test_swipe_right(data) {
            var stack = win.pageStack
            var page = stack.push(data.linked ? linkedViewerPage : viewerPage, {}, PageStackAction.Immediate)
            verify(page)
            var view = page.view
            compare(view.width, 540)
            compare(view.zoom, 0.5)
            compare(stack._noGrabbing, false)
            if (data.contentX >= 0) {
                view.zoomIn(2, Qt.point(270, 480), Qt.point(270, 480))
                compare(view.contentWidth, 1080)
                view.contentX = data.contentX
            }
            var before = view.contentX

            var touch = touchEvent(root)
            touch.press(0, root, 100, 480).commit()
            for (var x = 110; x <= 450; x += 10) {
                touch.move(0, root, x, 480).commit()
                wait(20)
            }
            if (data.back) {
                verify(stack._leftFlickDifference > 100, "the page moves: " + stack._leftFlickDifference)
                compare(view.contentX, before)
            } else {
                compare(stack._leftFlickDifference, 0)
                verify(view.contentX < before - 100, "the content moves: " + view.contentX)
            }
            touch.release(0, root, 450, 480).commit()
            tryCompare(stack, "depth", data.back ? 1 : 2)
            tryCompare(stack, "busy", false)
            tryCompare(stack, "_noGrabbing", false)
        }
    }
}
