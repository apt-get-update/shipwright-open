// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// `canceled` of a remorse item or popup is the user's or the app's cancel
// only. A list drag that takes the touch from the banner is no cancel: the
// countdown goes on and `triggered` still comes.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

ApplicationWindow {
    id: root
    width: 540
    height: 960
    property var log: []

    initialPage: Component {
        Page {
            property alias list: list
            property alias popup: popup

            SilicaListView {
                id: list
                anchors.fill: parent
                model: 40
                delegate: ListItem {
                    id: row
                    objectName: "row" + model.index
                    property alias remorse: remorse
                    contentHeight: 100
                    RemorseItem {
                        id: remorse
                        onTriggered: root.log.push("triggered")
                        onCanceled: root.log.push("canceled")
                    }
                }
            }
            SilicaFlickable {
                id: popupFlickable
                anchors.fill: parent
                visible: false
            }
            RemorsePopup {
                id: popup
                onTriggered: root.log.push("triggered")
                onCanceled: root.log.push("canceled")
            }
        }
    }

    TestCase {
        name: "ListsRemorse"
        when: windowShown

        property Item page: root.pageStack.currentPage

        function init() {
            failOnWarning(/.?/)
            root.log = []
            tryVerify(function() { return page && page.list.count === 40 })
            page.list.contentY = 0
        }

        function start(timeout) {
            var row = findChild(page, "row3")
            verify(row)
            row.remorse.execute(row, "Deleting", function() { root.log.push("deleted") }, timeout)
            tryCompare(row.remorse, "opacity", 1)
            verify(row.remorse.pending)
            compare(root.log, [])
            return row.remorse
        }

        function test_a_list_drag_is_no_cancel() {
            var remorse = start(1200)
            var taken = 0
            remorse.pressedChanged.connect(function() { if (!remorse.pressed) ++taken })
            mousePress(remorse, 200, 50)
            verify(remorse.pressed)
            for (var i = 1; i <= 10; ++i)
                mouseMove(remorse, 200, 50 - i * 10, 10)
            compare(taken, 1, "the list took the touch")
            verify(page.list.contentY > 0, "the list moved")
            mouseRelease(root, 200, 100)
            compare(root.log, [], "nothing canceled")
            verify(remorse.pending, "the countdown goes on")
            tryVerify(function() { return root.log.indexOf("deleted") >= 0 }, 8000)
            verify(root.log.indexOf("canceled") < 0, "log: " + root.log)
        }

        function test_a_tap_cancels_once() {
            var remorse = start(5000)
            mouseClick(remorse)
            compare(root.log, ["canceled"])
            verify(!remorse.pending)
        }

        function test_the_app_cancels() {
            var remorse = start(5000)
            remorse.cancel()
            compare(root.log, ["canceled"])

            root.log = []
            page.popup.execute("Clearing", function() { root.log.push("deleted") }, 5000)
            verify(page.popup.pending)
            page.popup.cancel()
            compare(root.log, ["canceled"])
            verify(!page.popup.pending)
        }
    }
}
