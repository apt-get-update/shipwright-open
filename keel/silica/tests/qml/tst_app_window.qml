// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ApplicationWindow as a Silica control: its palette and highlight are its
// items' too, dimmedRegionColor follows the palette, and _rotating is true
// while the page turns.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        deviceOrientation: Orientation.Portrait
        initialPage: Component { Page { allowedOrientations: Orientation.All } }
        SilicaItem { id: item }
        Label { id: label; text: "in the window" }
    }

    SignalSpy { id: rotatingSpy; target: win; signalName: "_rotatingChanged" }

    TestCase {
        name: "AppWindow"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            tryVerify(function() { return win.pageStack.currentPage !== null && !win.pageStack.busy })
        }

        function cleanup() {
            win.palette.highlightColor = undefined
            win.palette.primaryColor = undefined
            win.palette.highlightDimmerColor = undefined
            win.highlighted = false
            win.deviceOrientation = Orientation.Portrait
            tryCompare(win, "orientation", Orientation.Portrait, 3000)
            tryCompare(win, "_rotating", false, 3000)
        }

        function test_highlighted() {
            verify(win.highlighted !== undefined)
            compare(win.highlighted, false)
            compare(item.highlighted, false)
            win.highlighted = true
            compare(item.highlighted, true)
        }

        function test_palette() {
            compare(String(item.palette.primaryColor), String(Theme.primaryColor))
            win.palette.primaryColor = "#00ff00"
            compare(String(item.palette.primaryColor), "#00ff00")
            compare(String(label.color), "#00ff00")
            // The pages', too.
            compare(String(win.pageStack.currentPage.palette.primaryColor), "#00ff00")
            win.palette.primaryColor = undefined
            compare(String(label.color), String(Theme.primaryColor))
        }

        function test_dimmedRegionColor() {
            compare(String(win.dimmedRegionColor), String(Theme.highlightDimmerColor))
            win.palette.highlightDimmerColor = "#102030"
            compare(String(win.dimmedRegionColor), "#102030")
        }

        function test_rotating() {
            compare(win._rotating, false)
            rotatingSpy.clear()
            win.deviceOrientation = Orientation.Landscape
            tryCompare(win, "_rotating", true, 3000)
            // The rotation itself does not wait.
            compare(win._rotatingItem.rotation, 90)
            compare(win.orientation, Orientation.Landscape)
            tryCompare(win, "_rotating", false, 3000)
            compare(rotatingSpy.count, 2)
        }

        function test_selectOrientation() {
            compare(win._selectOrientation(Orientation.All), Orientation.Portrait)
            compare(win._selectOrientation(Orientation.Landscape), Orientation.Landscape)
            compare(win._selectOrientation(Orientation.All, Orientation.LandscapeInverted), Orientation.LandscapeInverted)
        }
    }
}
