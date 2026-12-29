// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The pages make room for the keyboard on the side it comes from, in each
// orientation, as Silica's. Its rectangle is in the window's own (portrait)
// coordinates: turned, its height on the screen is the rectangle's width.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960
    // As in an app's main.qml: the pages see the window through the context.
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { allowedOrientations: Orientation.All } }
    }

    TestCase {
        name: "Keyboard"
        when: windowShown

        function keyboard(w, h) { Qt.inputMethod.invokeAction(0, w * 10000 + h) }
        // The page's rectangle in the window.
        function shown() {
            var r = win.pageStack.currentPage.mapToItem(win, 0, 0, win.pageStack.currentPage.width,
                                                        win.pageStack.currentPage.height)
            return [r.x, r.y, r.width, r.height].map(Math.round).join()
        }

        function cleanup() {
            keyboard(0, 0)
            win.bottomMargin = 0
        }

        function test_room_data() {
            return [
                { tag: "portrait", orientation: Orientation.Portrait, w: 540, h: 300, page: "0,0,540,660" },
                { tag: "landscape", orientation: Orientation.Landscape, w: 250, h: 960, page: "250,0,290,960" },
                { tag: "portrait inverted", orientation: Orientation.PortraitInverted, w: 540, h: 300, page: "0,300,540,660" },
                { tag: "landscape inverted", orientation: Orientation.LandscapeInverted, w: 250, h: 960, page: "0,0,290,960" }
            ]
        }
        function test_room(row) {
            tryVerify(function() { return win.pageStack.currentPage !== null && !win.pageStack.busy })
            win.deviceOrientation = row.orientation
            tryCompare(win, "orientation", row.orientation)
            tryVerify(function() { return shown() === "0,0,540,960" }, 3000, "the whole window: " + shown())
            keyboard(row.w, row.h)
            tryVerify(function() { return shown() === row.page }, 3000)
            compare(shown(), row.page)
            keyboard(0, 0)
            tryVerify(function() { return shown() === "0,0,540,960" }, 3000)
        }

        function test_bottom_margin() { // the app's own, on the same side; the larger of the two
            win.deviceOrientation = Orientation.Landscape
            win.bottomMargin = 100
            tryVerify(function() { return shown() === "100,0,440,960" }, 3000)
            keyboard(250, 960)
            tryVerify(function() { return shown() === "250,0,290,960" }, 3000)
        }
    }
}
