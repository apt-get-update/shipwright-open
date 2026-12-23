// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A flick towards a closed pulley menu that would carry a little way past
// its inactive position, into the menu, is taken there by an animation that slows down
// as the flickable would, as in Silica:
// duration = sqrt(|2 * (contentY - inactive) / flickDeceleration|).
// monitorFlick() (from onFlickStarted) only arms the watch: the snap comes
// with the flick's velocity dropping below _snapCalculationVelocity.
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
        signal flickEnded()
        property real contentY: 400
        property real verticalVelocity: 0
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
        property real _snapThreshold: 80
        // sqrt(2 * flickDeceleration * _snapCalculationThreshold), 240 px
        property real _snapCalculationVelocity: Math.sqrt(2 * 1500 * 240)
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
            view.verticalVelocity = -2000 // set before flickStarted
            logic.monitorFlick()
            compare(spy.count, 0, "monitorFlick only arms")
            view.verticalVelocity = -1500 // fast: tracking
            view.contentY = 50
            view.verticalVelocity = -500 // slow: rests at 50 - 83.3 + 7 = -26.3
            compare(spy.count, 1)
            fuzzyCompare(spy.signalArguments[0][0], Math.sqrt(2 * 50 / 1500), 0.001)
            compare(spy.signalArguments[0][1], 0)
        }
    }
}
