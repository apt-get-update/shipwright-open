// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A flick toward a closed pull-down menu, measured on the phone: once the
// flick is slower than the menu's _snapCalculationVelocity, if it would come
// to rest a little way past the menu's rest position (less than
// _snapThreshold into the menu), the flick is cut there and an ease-out
// animation takes the list to the rest; the menu stays closed. A flick that
// would go much further is the list's own flick into its bound. Both flicks
// run into the bound, where Qt stops them by raising their deceleration;
// the logic projects with flickDeceleration, as native does (a faster flick
// is thus projected further into the menu: the measured v -5000 flick runs
// to the top, the v -2510 one is cut).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    SilicaListView {
        id: list
        property real flickEndY: NaN
        anchors.fill: parent
        model: 60
        header: PageHeader { title: "Snap" }
        onFlickEnded: flickEndY = contentY
        PullDownMenu {
            id: menu
            MenuItem { text: "A" }
            MenuItem { text: "B" }
        }
        delegate: BackgroundItem {}
    }

    TestCase {
        name: "PulleyFlickSnap"
        when: windowShown

        // Starts a flick at twice the gate speed (v0) from a distance D above
        // the menu's rest, so that the logic, when the flick crosses the
        // gate, projects its rest `past` beyond the menu's rest.
        // A flick that would run past the bound (the menu's rest: the list
        // does not overshoot) is stopped by Qt exactly there: its
        // deceleration is raised to a = v0² / 2D, while the logic projects
        // with flickDeceleration d. With G = gate², at the gate the view is
        // G / 2a = G D / v0² above the rest and the projection is
        // G / 2d - 7 below it, so past = G / 2d - 7 - G D / v0².
        function flickTowardsTheMenu(past) {
            tryCompare(list, "moving", false)
            var d = list.flickDeceleration
            var gate = menu._snapCalculationVelocity
            var v0 = 2 * gate
            verify(v0 <= list.maximumFlickVelocity, "the flick is not clamped")
            var g = gate * gate
            var distance = (g / (2 * d) - 7 - past) * v0 * v0 / g
            verify(distance > 0 && distance < v0 * v0 / (2 * d),
                   "the flick runs into the bound, from " + distance)
            list.contentY = menu._inactivePosition + distance
            list.flickEndY = NaN
            list.flick(0, v0) // contentY decreases
        }

        function test_flickJustIntoTheMenuSnapsToItsRest() {
            var past = menu._snapThreshold / 2
            flickTowardsTheMenu(past)
            tryCompare(list, "moving", false, 5000)
            tryCompare(list, "contentY", menu._inactivePosition, 2000)
            verify(!menu.active, "the menu stays closed")
            // The flick ends at the gate, well before the top.
            verify(list.flickEndY > menu._inactivePosition + menu._snapThreshold,
                   "flick cut at " + list.flickEndY + ", rest " + menu._inactivePosition)
            wait(100)
            compare(list.contentY, menu._inactivePosition)
            verify(!menu.active)
        }

        function test_flickFarIntoTheMenuIsAPlainFlick() {
            flickTowardsTheMenu(menu._snapThreshold * 2)
            tryCompare(list, "moving", false, 5000)
            tryCompare(list, "contentY", menu._inactivePosition, 2000)
            verify(!menu.active)
            verify(list.flickEndY < menu._inactivePosition + 2,
                   "flick ran to the bound, ended at " + list.flickEndY)
        }
    }
}
