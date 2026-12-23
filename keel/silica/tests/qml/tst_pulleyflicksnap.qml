// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A flick toward a closed pull-down menu, measured on the phone: once the
// flick is slower than the menu's _snapCalculationVelocity, if it would come
// to rest a little way past the menu's rest position (less than
// _snapThreshold into the menu), the flick is cut there and an ease-out
// animation takes the list to the rest; the menu stays closed. A flick that
// would go much further is the list's own flick into its bound.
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

        // Starts a flick at twice the gate speed from where, decelerating
        // at flickDeceleration, it crosses the gate with its projected rest
        // `past` beyond the menu's rest.
        function flickTowardsTheMenu(past) {
            tryCompare(list, "moving", false)
            var d = list.flickDeceleration
            var gate = menu._snapCalculationVelocity
            var rest = menu._inactivePosition
            // at the gate the rest is gate² / 2d - 7 above contentY
            var atGate = rest + gate * gate / (2 * d) - 7 - past
            list.contentY = atGate + 3 * gate * gate / (2 * d)
            list.flickEndY = NaN
            list.flick(0, 2 * gate) // contentY decreases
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
