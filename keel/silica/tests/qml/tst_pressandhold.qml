// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A Silica app holds a press for 600 ms before pressAndHold (measured on
// the phone: Qt.styleHints.mousePressAndHoldInterval), not Qt 6's 800 ms:
// a list item's context menu opens 600 ms after the press.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    Column {
        width: parent.width
        y: 200
        ListItem {
            id: listItem
            menu: ContextMenu {
                id: menu
                MenuItem { text: "Item" }
            }
        }
    }

    BackgroundItem {
        id: background
        y: 700
    }

    SignalSpy { id: held; target: background; signalName: "pressAndHold" }

    TestCase {
        name: "PressAndHold"
        when: windowShown

        function test_interval() {
            compare(Qt.styleHints.mousePressAndHoldInterval, 600)
        }

        // Milliseconds from a press until `done()` (tryCompare's own timeout
        // counts its polls, not the clock).
        function heldFor(target, done) {
            var start = Date.now()
            mousePress(target, target.width / 2, target.height / 2)
            while (!done() && Date.now() - start < 2000)
                wait(5)
            var elapsed = Date.now() - start
            mouseRelease(target, target.width / 2, target.height / 2)
            return elapsed
        }

        function test_holdFires() {
            var ms = heldFor(background, function () { return held.count > 0 })
            verify(ms >= 550 && ms < 700, "pressAndHold after " + ms + " ms")
        }

        function test_menuOpens() {
            var ms = heldFor(listItem, function () { return listItem.menuOpen })
            verify(ms >= 550 && ms < 800, "menu open after " + ms + " ms")
            menu.close()
            tryCompare(listItem, "menuOpen", false)
        }
    }
}
