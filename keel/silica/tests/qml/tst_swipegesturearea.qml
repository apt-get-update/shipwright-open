// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// SwipeGestureArea (Sailfish.Silica.private), as in Silica's behaviour spec:
// threshold capture (X first, inclusive), origin rebase, signed swipeAmount,
// direction flips, allowed / force grab rules, endGesture, the setters'
// mid-gesture rules and the thresholdY getter that reads thresholdX.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 400
    height: 400

    Component {
        id: areaComponent
        Private.SwipeGestureArea {
            id: area
            property var log: []
            property alias child: child
            anchors.fill: parent
            thresholdX: 20
            thresholdY: 30
            forceDirections: Private.SwipeGestureArea.DirectionAll
            onDirectionChanged: log.push("direction")
            onSwipeAmountChanged: log.push("swipeAmount")
            onGestureInProgressChanged: log.push("gestureInProgress")
            MouseArea {
                id: child
                property bool wasCanceled: false
                anchors.fill: parent
                onCanceled: wasCanceled = true
            }
        }
    }

    TestCase {
        name: "SwipeGestureArea"
        when: windowShown

        function createArea(props) {
            var area = createTemporaryObject(areaComponent, root, props || {})
            verify(area)
            return area
        }

        function cleanup() {
            mouseRelease(root, 0, 0)
        }

        function test_enums() {
            compare(Private.SwipeGestureArea.DirectionNone, 0)
            compare(Private.SwipeGestureArea.DirectionLeft, 1)
            compare(Private.SwipeGestureArea.DirectionRight, 2)
            compare(Private.SwipeGestureArea.DirectionUp, 4)
            compare(Private.SwipeGestureArea.DirectionDown, 8)
            compare(Private.SwipeGestureArea.DirectionHorizontal, 3)
            compare(Private.SwipeGestureArea.DirectionVertical, 12)
            compare(Private.SwipeGestureArea.DirectionAll, 15)
        }

        function test_initial_state() {
            var area = createArea({ forceDirections: Private.SwipeGestureArea.DirectionNone })
            verify(area.swipeEnabled)
            compare(area.allowedDirections, Private.SwipeGestureArea.DirectionAll)
            compare(area.forceDirections, Private.SwipeGestureArea.DirectionNone)
            compare(area.direction, Private.SwipeGestureArea.DirectionNone)
            compare(area.swipeAmount, 0)
            verify(!area.gestureInProgress)
        }

        // Silica's thresholdY getter returns the X threshold; the capture
        // still uses the Y value that was set.
        function test_thresholdY_reads_thresholdX() {
            var area = createArea()
            compare(area.thresholdX, 20)
            compare(area.thresholdY, 20)
            var changes = 0
            area.thresholdYChanged.connect(function() { changes++ })
            area.thresholdY = 50
            compare(changes, 1)
            compare(area.thresholdY, 20)
            mousePress(root, 100, 100)
            mouseMove(root, 100, 140)
            compare(area.direction, Private.SwipeGestureArea.DirectionNone, "40 < real thresholdY 50")
            mouseMove(root, 100, 150)
            compare(area.direction, Private.SwipeGestureArea.DirectionDown)
        }

        function test_capture_x_inclusive() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 119, 100)
            compare(area.direction, Private.SwipeGestureArea.DirectionNone)
            verify(!area.gestureInProgress)
            mouseMove(root, 120, 100)
            compare(area.direction, Private.SwipeGestureArea.DirectionRight)
            verify(area.gestureInProgress)
            compare(area.swipeAmount, 0, "origin rebased on capture")
        }

        function test_capture_x_before_y() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 80, 160)
            compare(area.direction, Private.SwipeGestureArea.DirectionLeft)
        }

        function test_capture_vertical() {
            var area = createArea()
            mousePress(root, 100, 200)
            mouseMove(root, 110, 171)
            compare(area.direction, Private.SwipeGestureArea.DirectionNone)
            mouseMove(root, 110, 170)
            compare(area.direction, Private.SwipeGestureArea.DirectionUp)
            verify(area.gestureInProgress)
            mouseMove(root, 300, 150)
            compare(area.swipeAmount, -20, "locked to the vertical axis")
            compare(area.direction, Private.SwipeGestureArea.DirectionUp)
        }

        function test_signed_amount_and_flip() {
            var area = createArea()
            mousePress(root, 200, 100)
            mouseMove(root, 180, 100)
            compare(area.direction, Private.SwipeGestureArea.DirectionLeft)
            mouseMove(root, 150, 100)
            compare(area.swipeAmount, -30)
            compare(area.direction, Private.SwipeGestureArea.DirectionLeft)
            mouseMove(root, 190, 100)
            compare(area.swipeAmount, 10)
            compare(area.direction, Private.SwipeGestureArea.DirectionRight)
            mouseMove(root, 170, 100)
            compare(area.swipeAmount, -10)
            compare(area.direction, Private.SwipeGestureArea.DirectionLeft)
        }

        function test_signal_order() {
            var area = createArea()
            mousePress(root, 100, 100)
            area.log = []
            mouseMove(root, 125, 100)
            compare(area.log, ["direction", "swipeAmount", "gestureInProgress"])
            area.log = []
            mouseMove(root, 110, 100)
            compare(area.log, ["direction", "swipeAmount"])
            area.log = []
            mouseMove(root, 105, 100)
            compare(area.log, ["swipeAmount"])
        }

        function test_not_allowed_stays_captured() {
            var area = createArea({ allowedDirections: Private.SwipeGestureArea.DirectionHorizontal })
            mousePress(root, 100, 100)
            mouseMove(root, 100, 140)
            compare(area.direction, Private.SwipeGestureArea.DirectionDown)
            verify(!area.gestureInProgress)
            verify(area.child.pressed, "the child keeps the grab")
            mouseMove(root, 200, 140)
            compare(area.direction, Private.SwipeGestureArea.DirectionDown, "locked: no new capture")
            verify(!area.gestureInProgress)
        }

        function test_other_grabber_not_forced_aborts() {
            var area = createArea({ forceDirections: Private.SwipeGestureArea.DirectionVertical })
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            compare(area.direction, Private.SwipeGestureArea.DirectionRight)
            verify(!area.gestureInProgress)
            verify(area.child.pressed, "not stolen")
            mouseMove(root, 130, 200)
            compare(area.direction, Private.SwipeGestureArea.DirectionRight, "aborted for this press")
            verify(!area.gestureInProgress)
        }

        function test_forced_steals_grab() {
            var area = createArea({ forceDirections: Private.SwipeGestureArea.DirectionHorizontal })
            mousePress(root, 100, 100)
            verify(area.child.pressed)
            mouseMove(root, 130, 100)
            verify(area.gestureInProgress)
            verify(!area.child.pressed)
            verify(area.child.wasCanceled)
            mouseMove(root, 160, 100)
            compare(area.swipeAmount, 30, "moves now reach the area")
        }

        function test_endGesture_keeps_values() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            mouseMove(root, 160, 100)
            area.log = []
            area.endGesture()
            compare(area.log, ["gestureInProgress"])
            verify(!area.gestureInProgress)
            compare(area.swipeAmount, 30)
            compare(area.direction, Private.SwipeGestureArea.DirectionRight)
            mouseMove(root, 300, 100)
            compare(area.swipeAmount, 30, "ended: no more updates")
        }

        function test_release_ends_gesture() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            verify(area.gestureInProgress)
            mouseRelease(root, 130, 100)
            verify(!area.gestureInProgress)
        }

        function test_disable_mid_press() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            verify(area.gestureInProgress)
            area.swipeEnabled = false
            verify(!area.gestureInProgress)
            mouseRelease(root, 130, 100)
            mousePress(root, 100, 100)
            mouseMove(root, 200, 100)
            compare(area.swipeAmount, 0)
            verify(!area.gestureInProgress, "a disabled area does not capture")
        }

        function test_allowed_change_mid_gesture() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            var changes = 0
            area.allowedDirectionsChanged.connect(function() { changes++ })
            area.allowedDirections = Private.SwipeGestureArea.DirectionRight
            verify(area.gestureInProgress, "still allowed")
            compare(changes, 1)
            area.allowedDirections = Private.SwipeGestureArea.DirectionVertical
            verify(!area.gestureInProgress, "no longer allowed")
            compare(changes, 2)
        }

        function test_force_change_while_holding_grab() {
            var area = createArea()
            mousePress(root, 100, 100)
            mouseMove(root, 130, 100)
            var changes = 0
            area.forceDirectionsChanged.connect(function() { changes++ })
            area.forceDirections = Private.SwipeGestureArea.DirectionNone
            verify(area.gestureInProgress, "the area holds the grab itself")
            compare(changes, 1)
        }
    }
}
