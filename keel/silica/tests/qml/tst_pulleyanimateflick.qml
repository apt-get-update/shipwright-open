// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A flick towards a closed pulley menu that would pass its inactive
// position is stopped there by an animation that slows down as the
// flickable would, as in Silica:
// duration = sqrt(2 * distance / flickDeceleration).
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
        property real contentY: 400
        property real verticalVelocity: -2000
        property real flickDeceleration: 1500
        property bool moving: true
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
        property bool active: false
        property bool _activationPermitted: true
        property bool _activationInhibited: false
        Private.PulleyMenuLogic {
            id: logic
            pullDownType: true
            flickable: view
        }
    }

    SignalSpy { id: spy; target: logic; signalName: "animateFlick" }

    TestCase {
        name: "PulleyAnimateFlick"

        function test_duration() {
            logic.monitorFlick()
            compare(spy.count, 1)
            fuzzyCompare(spy.signalArguments[0][0], Math.sqrt(2 * 400 / 1500), 0.001)
            compare(spy.signalArguments[0][1], 0)
        }
    }
}
