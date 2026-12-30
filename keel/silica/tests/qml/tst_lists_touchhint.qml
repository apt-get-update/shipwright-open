// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TouchInteractionHint.start() while the hint runs: the loop it is in goes
// on, only the loop count starts again. restart() begins from the start.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Component {
        id: hintComponent
        TouchInteractionHint {
            property int ended
            direction: TouchInteraction.Right
            onRunningChanged: if (!running) ++ended
        }
    }

    TestCase {
        name: "ListsTouchHint"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        // One loop takes 1600 ms (800 ms of movement, 800 ms of pause).
        function runFor(again) {
            var hint = createTemporaryObject(hintComponent, root, { loops: 1 })
            verify(hint)
            var begin = Date.now()
            hint.start()
            verify(hint.running)
            wait(1000)
            compare(hint.ended, 0)
            again(hint)
            verify(hint.running)
            tryVerify(function() { return !hint.running }, 5000)
            return Date.now() - begin
        }

        function test_start_goes_on() {
            var ms = runFor(function(hint) { hint.start(); compare(hint.ended, 0) })
            verify(ms > 1400 && ms < 2300, "ms: " + ms)
        }

        function test_restart_begins_again() {
            var ms = runFor(function(hint) { hint.restart() })
            verify(ms > 2400, "ms: " + ms)
        }

        function test_start_counts_the_loops_again() {
            var hint = createTemporaryObject(hintComponent, root, { loops: 2, _testMode: true })
            verify(hint)
            hint.start()
            tryCompare(hint, "_loopsRun", 1)
            hint.start()
            compare(hint._loopsRun, 0)
            tryVerify(function() { return hint._loopsRun === 2 && !hint.running })
            wait(100)
            compare(hint.running, false)
            compare(hint._loopsRun, 2)
        }
    }
}
