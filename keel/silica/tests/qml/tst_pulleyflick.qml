// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A flick towards a closed pulley menu that rests at the flickable's bound
// is the flickable's own flick: it stops at the menu's rest position, and a
// tap stops it without clicking the item under the finger, as in Silica.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    SilicaFlickable {
        id: flick
        property int clicks: 0
        anchors.fill: parent
        contentHeight: col.height
        PushUpMenu {
            id: menu
            MenuItem { text: "Item" }
        }
        Column {
            id: col
            width: parent.width
            Repeater {
                model: 60
                BackgroundItem { onClicked: flick.clicks++ }
            }
        }
    }

    TestCase {
        name: "PulleyFlick"
        when: windowShown

        function flickUp() {
            flick.contentY = 1500
            flick.clicks = 0
            var x = root.width / 2
            mousePress(flick, x, 800)
            for (var i = 1; i <= 8; ++i)
                mouseMove(flick, x, 800 - 62 * i, 16)
            mouseRelease(flick, x, 304, Qt.LeftButton, Qt.NoModifier, 16)
        }

        function test_tap_stops_the_flick_without_a_click() {
            flickUp()
            wait(150)
            verify(flick.moving, "still flicking")
            mouseClick(flick, root.width / 2, 480)
            tryCompare(flick, "moving", false)
            compare(flick.clicks, 0, "the tap only stops the list")
            verify(flick.contentY < menu._inactivePosition - 10, "stopped before the end")
        }

        function test_flick_stops_at_the_menu() {
            flickUp()
            tryCompare(flick, "moving", false, 5000)
            compare(flick.contentY, menu._inactivePosition)
            verify(!menu.active)
        }
    }
}
