// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TouchBlocker, as Silica's C++ has it:
//  - `target` (an item, held weakly, notify targetChanged); setting it
//    moves the TouchBlocker's event filter from the old target to the new
//    one; a destroyed target reads null;
//  - the filter consumes the target's mouse press, move and release and
//    its touch begin, update and end, whatever the blocker's `enabled`;
//    double click, wheel and hover reach the target;
//  - the filter sits on the target itself: the target's children still
//    get their own input;
//  - the item, as ApplicationWindow uses it (anchors.fill, `enabled`),
//    takes presses of every button, double clicks and touches on its own
//    area; wheel and hover go through to what is under it, and it keeps
//    no grab, so a Flickable under it may still take a drag.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    // A blocker of no size: only its filter acts.
    TouchBlocker { id: filter; width: 0; height: 0 }

    MouseArea {
        id: areaA
        x: 0; y: 0; width: 200; height: 200
        hoverEnabled: true
        property int wheels: 0
        onWheel: function(wheel) { wheels++; wheel.accepted = true }

        MouseArea { id: child; x: 150; y: 150; width: 50; height: 50 }
    }
    MouseArea { id: areaB; x: 300; y: 0; width: 200; height: 200 }
    MultiPointTouchArea {
        id: touchArea
        x: 0; y: 250; width: 200; height: 200
        property int presses: 0
        onPressed: presses++
    }

    // The overlay: a blocker over a MouseArea, in a Flickable.
    Flickable {
        id: flick
        x: 0; y: 500; width: 540; height: 400
        contentHeight: 2000
        MouseArea {
            id: under
            width: 540; height: 400
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property int wheels: 0
            onWheel: function(wheel) { wheels++; wheel.accepted = true }
        }
        MultiPointTouchArea {
            id: touchUnder
            width: 540; height: 400
            mouseEnabled: false
            property int presses: 0
            onPressed: presses++
        }
        TouchBlocker { id: overlay; anchors.fill: under; enabled: false }
    }

    Component { id: itemComponent; Item { width: 10; height: 10 } }

    SignalSpy { id: targetChanges; target: filter; signalName: "targetChanged" }
    SignalSpy { id: clicksA; target: areaA; signalName: "clicked" }
    SignalSpy { id: doubleClicksA; target: areaA; signalName: "doubleClicked" }
    SignalSpy { id: clicksB; target: areaB; signalName: "clicked" }
    SignalSpy { id: childClicks; target: child; signalName: "clicked" }
    SignalSpy { id: underClicks; target: under; signalName: "clicked" }
    SignalSpy { id: underDoubleClicks; target: under; signalName: "doubleClicked" }

    TestCase {
        name: "TouchBlocker"
        when: windowShown

        function init() {
            filter.target = null
            filter.enabled = true
            overlay.enabled = false
            flick.contentY = 0
            areaA.wheels = 0
            under.wheels = 0
            touchArea.presses = 0
            touchUnder.presses = 0
            targetChanges.clear()
            clicksA.clear()
            doubleClicksA.clear()
            clicksB.clear()
            childClicks.clear()
            underClicks.clear()
            underDoubleClicks.clear()
            mouseMove(root, 520, 470)
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
        }

        // --- API -------------------------------------------------------
        function test_target_property() {
            compare(filter.target, null)
            filter.target = areaA
            compare(filter.target, areaA)
            compare(targetChanges.count, 1)
            filter.target = areaA
            compare(targetChanges.count, 1, "same target: no notify")
            filter.target = null
            compare(filter.target, null)
            compare(targetChanges.count, 2)
        }

        function test_target_destroyed() {
            var item = itemComponent.createObject(root)
            filter.target = item
            targetChanges.clear()
            item.destroy()
            wait(0)
            tryCompare(filter, "target", null)
            compare(targetChanges.count, 0, "no notify when the target dies")
            filter.target = null
            compare(targetChanges.count, 0, "null over a dead target: no notify")
        }

        // --- the filter on the target ------------------------------------
        function test_target_tap_blocked() {
            filter.target = areaA
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 0, "tap on the target consumed")
            verify(!areaA.pressed)
            filter.target = null
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 1, "no target: the tap passes")
        }

        function test_target_filter_ignores_enabled() {
            filter.target = areaA
            filter.enabled = false
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 0, "a disabled blocker still filters")
            filter.visible = false
            mouseClick(areaA, 60, 60)
            compare(clicksA.count, 0, "an invisible blocker still filters")
            filter.visible = true
        }

        function test_target_double_click_passes() {
            filter.target = areaA
            mouseDoubleClickSequence(areaA, 50, 50)
            compare(clicksA.count, 0)
            compare(doubleClicksA.count, 1, "double click reaches the target")
        }

        function test_target_wheel_passes() {
            filter.target = areaA
            mouseWheel(areaA, 50, 50, 0, -120)
            compare(areaA.wheels, 1, "wheel reaches the target")
        }

        function test_target_hover_passes() {
            filter.target = areaA
            mouseMove(areaA, 50, 50)
            mouseMove(areaA, 60, 60)
            verify(areaA.containsMouse, "hover reaches the target")
        }

        function test_target_touch_blocked() {
            filter.target = touchArea
            filter.enabled = false
            var seq = touchEvent(touchArea)
            seq.press(0, touchArea, 50, 50).commit()
            seq.release(0, touchArea, 50, 50).commit()
            compare(touchArea.presses, 0, "touch on the target consumed")
            filter.target = null
            seq.press(0, touchArea, 50, 50).commit()
            seq.release(0, touchArea, 50, 50).commit()
            compare(touchArea.presses, 1, "no target: the touch passes")
        }

        function test_target_swap() {
            filter.target = areaA
            filter.target = areaB
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 1, "the old target is free again")
            mouseClick(areaB, 50, 50)
            compare(clicksB.count, 0, "the new target is blocked")
        }

        function test_target_children_pass() {
            filter.target = areaA
            mouseClick(child, 25, 25)
            compare(childClicks.count, 1, "the filter is on the target only")
            compare(clicksA.count, 0)
        }

        // --- the item as an overlay ---------------------------------------
        function test_overlay_blocks_presses() {
            overlay.enabled = true
            mouseClick(under, 100, 100)
            compare(underClicks.count, 0, "left tap under the blocker")
            mouseClick(under, 100, 100, Qt.RightButton)
            compare(underClicks.count, 0, "right tap under the blocker")
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
            mouseDoubleClickSequence(under, 100, 100)
            compare(underDoubleClicks.count, 0, "double click under the blocker")
        }

        function test_overlay_blocks_touch() {
            overlay.enabled = true
            var seq = touchEvent(touchUnder)
            seq.press(0, touchUnder, 100, 100).commit()
            seq.release(0, touchUnder, 100, 100).commit()
            compare(touchUnder.presses, 0, "touch under the blocker")
        }

        function test_overlay_wheel_and_hover_pass() {
            overlay.enabled = true
            mouseWheel(under, 100, 100, 0, -120)
            compare(under.wheels, 1, "wheel goes under the blocker")
            mouseMove(under, 100, 100)
            mouseMove(under, 110, 110)
            verify(under.containsMouse, "hover goes under the blocker")
        }

        function test_overlay_disabled_passes() {
            mouseClick(under, 100, 100)
            compare(underClicks.count, 1)
            var seq = touchEvent(touchUnder)
            seq.press(0, touchUnder, 100, 100).commit()
            seq.release(0, touchUnder, 100, 100).commit()
            compare(touchUnder.presses, 1)
        }

        function test_overlay_keeps_no_grab() {
            overlay.enabled = true
            mousePress(flick, 270, 300)
            for (var i = 1; i <= 10; ++i)
                mouseMove(flick, 270, 300 - 20 * i, 16)
            mouseRelease(flick, 270, 100)
            verify(flick.contentY > 0, "the Flickable took the drag")
            compare(underClicks.count, 0)
        }
    }
}
