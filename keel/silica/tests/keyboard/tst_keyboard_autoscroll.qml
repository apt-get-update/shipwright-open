// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The keyboard slides in under a text field that has the focus. The window
// makes the page shorter in steps: the page scrolls once, when they are over.
// A window that leaves the page alone (_resizeContent false) scrolls nothing.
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
        initialPage: Component {
            Page {
                property alias view: view
                property alias field: field
                SilicaFlickable {
                    id: view
                    anchors.fill: parent
                    contentHeight: 2000
                    TextField {
                        id: field
                        y: 800
                        width: parent.width
                        label: "Name"
                    }
                }
            }
        }
    }

    SignalSpy { id: moves; signalName: "contentYChanged" }
    SignalSpy { id: steps; signalName: "heightChanged" }

    TestCase {
        name: "KeyboardAutoScroll"
        when: windowShown

        property Item page

        function keyboard(w, h) { Qt.inputMethod.invokeAction(0, w * 10000 + h) }

        function init() {
            failOnWarning(/.?/)
            tryVerify(function() { return win.pageStack.currentPage !== null && !win.pageStack.busy })
            page = win.pageStack.currentPage
            page.view.contentY = 0
            page.field.forceActiveFocus()
            verify(page.field._editor.activeFocus)
            wait(300)
            compare(page.view.contentY, 0) // in view
            compare(page.view.height, 960)
            moves.target = page.view
            steps.target = page.view
            moves.clear()
            steps.clear()
        }

        function cleanup() {
            keyboard(0, 0)
            win._resizeContent = true
            tryCompare(page.view, "height", 960)
            page.field.focus = false
            wait(100)
        }

        function test_scrolls_once_after_the_slide() {
            // The view's height at each move of the page.
            var heights = []
            function moved() { heights.push(page.view.height) }
            page.view.contentYChanged.connect(moved)
            keyboard(540, 300)
            tryCompare(page.view, "height", 660)
            var foot = page.field.y + page.field.height
            tryCompare(page.view, "contentY", foot - 660)
            wait(200)
            page.view.contentYChanged.disconnect(moved)
            verify(steps.count > 1, "slides in steps: " + steps.count)
            compare(heights, [660])
            verify(page.field._editor.activeFocus)
        }

        function test_page_that_stays_is_not_scrolled() {
            win._resizeContent = false
            keyboard(540, 300)
            wait(600)
            compare(steps.count, 0)
            compare(moves.count, 0)
            compare(page.view.contentY, 0)
        }
    }
}
