// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PulleyMenuLogic's flick prediction, as in Silica:
//  - monitorFlick() arms; a velocity above the menu's
//    _snapCalculationVelocity starts tracking; the first velocity below it
//    projects the rest position contentY + v|v/d|/2 - 7 sign(v); if that is
//    above _inactivePosition by less than _snapThreshold (native reads the
//    menu type from a property no menu has, so both menus take this one
//    test; measured on the phone for pull-down: a flick that would carry a
//    little way into the closed menu is cut and eased to its rest; one that
//    stops short is the QML's movementEnded snap. Push-up: a flick that
//    would stop a little short of the rest is carried there),
//    animateFlick(sqrt(|2 (contentY - inactive) / d|), inactive); then idle
//    again;
//    flickEnded disarms;
//  - outOfBounds(): the release point, carried on at the flickable's
//    velocity for the time since the last move, against the window edge on
//    the menu's far side, within Theme.paddingMedium.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    // What PulleyMenuLogic reads of a flickable and of its menu.
    Item {
        id: view
        signal flickEnded()
        property real contentY: 100
        property real verticalVelocity: 0
        property real flickDeceleration: 1500
        property bool moving: true
        property bool dragging: false
        property real contentHeight: 3000
        anchors.fill: parent
    }
    Item {
        id: menu
        property real _inactivePosition: 0
        property real _finalPosition: -200
        property real _snapThreshold: 80
        property real _snapCalculationVelocity: 1000
        property bool active: false
        property bool _activationPermitted: true
        property bool _activationInhibited: false
        property Item _contentColumn: Item { height: 100 }
        Private.PulleyMenuLogic {
            id: logic
            pullDownType: true
            flickable: view
        }
    }

    SignalSpy { id: spy; target: logic; signalName: "animateFlick" }

    TestCase {
        name: "PulleyFlickPrediction"
        when: windowShown

        function init() {
            logic.pullDownType = true
            menu._inactivePosition = 0
            view.verticalVelocity = 0
            view.contentY = 100
            view.flickEnded() // idle
            spy.clear()
        }

        function flick(fast, slow) {
            logic.monitorFlick()
            view.verticalVelocity = fast
            view.verticalVelocity = slow
        }

        function test_monitorAloneDoesNotAnimate() {
            view.verticalVelocity = -2000
            logic.monitorFlick()
            compare(spy.count, 0)
        }

        function test_overshootSnaps() {
            // rest = 50 - 0.5 * 500 * 500 / 1500 + 7 = -26.3: 26.3 past the menu's rest
            view.contentY = 50
            flick(-1200, -500)
            compare(spy.count, 1)
            fuzzyCompare(spy.signalArguments[0][0], Math.sqrt(2 * 50 / 1500), 0.0001)
            compare(spy.signalArguments[0][1], 0)
        }

        function test_onlyOnce() {
            view.contentY = 50
            flick(-1200, -500)
            view.verticalVelocity = -1200
            view.verticalVelocity = -400
            compare(spy.count, 1)
        }

        function test_restingShortOfTheMenuDoesNotSnap() {
            // rest 23.7: the flick stops on its own, movementEnded's snap takes over
            flick(-1200, -500)
            compare(spy.count, 0)
        }

        function test_farPastTheMenuDoesNotSnap() {
            view.contentY = -10 // rest -86.3: 86.3 past, more than _snapThreshold
            flick(-1200, -500)
            compare(spy.count, 0)
        }

        function test_restingFarFromTheMenuDoesNotSnap() {
            view.contentY = 300 // rest 223.7
            flick(-1200, -500)
            compare(spy.count, 0)
        }

        function test_slowFlickIsNotTracked() {
            view.contentY = 50
            logic.monitorFlick()
            view.verticalVelocity = -900
            view.verticalVelocity = -500
            compare(spy.count, 0)
        }

        function test_flickEndedDisarms() {
            view.contentY = 50
            logic.monitorFlick()
            view.verticalVelocity = -1200
            view.flickEnded()
            view.verticalVelocity = -500
            compare(spy.count, 0)
        }

        // As in Silica, the push-up menu takes the same comparison: a flick
        // that would stop a little short of its rest is carried there.
        function test_pushUpShortSnaps() {
            logic.pullDownType = false
            menu._inactivePosition = 2000
            view.contentY = 1900 // rest = 1900 + 83.3 - 7 = 1976.3, 23.7 short
            flick(1200, 500)
            compare(spy.count, 1)
            fuzzyCompare(spy.signalArguments[0][0], Math.sqrt(2 * 100 / 1500), 0.0001)
            compare(spy.signalArguments[0][1], 2000)
        }

        function test_pushUpPastDoesNotSnap() {
            logic.pullDownType = false
            menu._inactivePosition = 2000
            view.contentY = 1950 // rest 2026.3, past the rest
            flick(1200, 500)
            compare(spy.count, 0)
        }

        function test_pushUpFarShortDoesNotSnap() {
            logic.pullDownType = false
            menu._inactivePosition = 2000
            view.contentY = 1800 // rest 1876.3, 123.7 short: more than _snapThreshold
            flick(1200, 500)
            compare(spy.count, 0)
        }

        // --- outOfBounds ------------------------------------------------
        // As in Silica, the release point is recorded only while the logic
        // has the menu active: a drag into the menu opens it first.
        function releaseAt(y) {
            view.dragging = true
            view.contentY = logic.pullDownType ? -10 : 10
            view.dragging = false
            verify(menu.active)
            mousePress(root, 270, 480)
            mouseMove(root, 270, y)
            mouseRelease(root, 270, y)
        }

        function test_pullDownReleasedAtTheBottomEdge() {
            releaseAt(955)
            verify(logic.outOfBounds())
            releaseAt(500)
            verify(!logic.outOfBounds())
        }

        function test_pushUpReleasedAtTheTopEdge() {
            logic.pullDownType = false
            releaseAt(5)
            verify(logic.outOfBounds())
            releaseAt(500)
            verify(!logic.outOfBounds())
        }
    }
}
