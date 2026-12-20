// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// finalPositionReached, as Silica's C++ has it: emitted once when the
// flickable's contentY lands exactly on the menu's final position, whether
// a drag or a flick brought it there; leaving the position re-arms it.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    width: 540
    height: 960

    // What PulleyMenuLogic reads of a flickable and of its menu.
    Item {
        id: view
        property real contentY: 0
        property real verticalVelocity: 0
        property real flickDeceleration: 1500
        property bool moving: false
        property bool dragging: false
        property int boundsBehavior: Flickable.DragAndOvershootBounds
        property real originY: 0
        property real topMargin: 0
        property real bottomMargin: 0
        property real contentHeight: 3000
        height: 960
    }
    Item {
        id: menu
        property real _inactivePosition: 0
        property real _finalPosition: -200
        property bool active: true
        property bool _activationPermitted: true
        property bool _activationInhibited: false
        property bool _changingListView: false
        Private.PulleyMenuLogic {
            id: logic
            pullDownType: true
            flickable: view
        }
    }

    SignalSpy { id: spy; target: logic; signalName: "finalPositionReached" }

    TestCase {
        name: "PulleyFinalPosition"

        function init() {
            view.dragging = false
            view.moving = false
            view.contentY = 0
            spy.clear()
        }

        // A flick (no drag) that comes to rest on the final position.
        function test_flickReaches() {
            view.moving = true
            view.contentY = -150
            compare(spy.count, 0)
            view.contentY = -200
            compare(spy.count, 1)
        }

        // Latched: once per arrival, again after leaving the position.
        function test_latch() {
            view.dragging = true
            view.contentY = -200
            compare(spy.count, 1)
            view.contentY = -200.000001
            view.contentY = -200
            compare(spy.count, 2)
            view.contentY = -199.8
            compare(spy.count, 2)
            view.contentY = -200
            compare(spy.count, 3)
        }

        // Exact: near the final position is not on it.
        function test_exact() {
            view.dragging = true
            view.contentY = -199.7
            compare(spy.count, 0)
        }
    }
}
