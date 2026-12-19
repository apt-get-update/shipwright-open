// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A pull-down menu let go in a flick opens all the way, as in Silica. Qt 6
// starts a movement again after the release flick; the menu's flick
// animation must go on through it.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    SilicaFlickable {
        id: flick
        anchors.fill: parent
        contentHeight: root.height * 3
        PullDownMenu {
            id: menu
            MenuItem { text: "A" }
            MenuItem { text: "B" }
        }
    }

    TestCase {
        name: "PulleyRelease"
        when: windowShown

        function test_release_flick_opens() {
            tryCompare(flick, "contentY", menu._inactivePosition)
            var x = root.width / 2
            var y = 100
            mousePress(flick, x, y)
            for (var i = 0; i < 100 && !menu.active; ++i) {
                y += 10
                mouseMove(flick, x, y, 5)
            }
            verify(menu.active, "the drag opened the menu")
            for (i = 0; i < 4; ++i) {
                y += 10
                mouseMove(flick, x, y, 5)
            }
            mouseRelease(flick, x, y, Qt.LeftButton, Qt.NoModifier, 5)
            tryCompare(flick, "contentY", menu._finalPosition)
            verify(menu.active)
            wait(500)
            compare(flick.contentY, menu._finalPosition, "stays open")
            verify(menu.active)
        }
    }
}
