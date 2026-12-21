// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TouchBlocker, as Silica's C++ has it:
//  - `target` (an item, notify targetChanged); setting it moves the
//    TouchBlocker's event filter from the old target to the new one;
//  - while the TouchBlocker is enabled the filter consumes the target's
//    taps, touches, wheel and hover; disabled, everything passes;
//  - the filter sits on the target itself: the target's children still
//    get their own input;
//  - the item, as ApplicationWindow uses it (anchors.fill, `enabled`),
//    takes every tap, wheel and hover over its area, and a Flickable under
//    it cannot steal its press.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    // A blocker of no size: only its filter acts.
    TouchBlocker { id: filter; width: 0; height: 0; enabled: false }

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
            property int wheels: 0
            onWheel: function(wheel) { wheels++; wheel.accepted = true }
        }
        TouchBlocker { id: overlay; anchors.fill: under; enabled: false }
    }

    Component { id: itemComponent; Item { width: 10; height: 10 } }

    SignalSpy { id: targetChanges; target: filter; signalName: "targetChanged" }
    SignalSpy { id: clicksA; target: areaA; signalName: "clicked" }
    SignalSpy { id: clicksB; target: areaB; signalName: "clicked" }
    SignalSpy { id: childClicks; target: child; signalName: "clicked" }
    SignalSpy { id: underClicks; target: under; signalName: "clicked" }

    TestCase {
        name: "TouchBlocker"
        when: windowShown

        function init() {
            if ("target" in filter)
                filter.target = null
            filter.enabled = false
            overlay.enabled = false
            flick.contentY = 0
            areaA.wheels = 0
            under.wheels = 0
            touchArea.presses = 0
            targetChanges.clear()
            clicksA.clear()
            clicksB.clear()
            childClicks.clear()
            underClicks.clear()
            mouseMove(root, 520, 470)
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
            compare(filter.target, item)
            item.destroy()
            wait(0)
            tryCompare(filter, "target", null)
        }

        // --- the filter on the target ------------------------------------
        function test_target_tap_blocked() {
            filter.target = areaA
            filter.enabled = true
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 0, "tap on the target consumed")
            verify(!areaA.pressed)
            filter.enabled = false
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 1, "disabled: the tap passes")
        }

        function test_target_wheel_blocked() {
            filter.target = areaA
            filter.enabled = true
            mouseWheel(areaA, 50, 50, 0, -120)
            compare(areaA.wheels, 0, "wheel on the target consumed")
            filter.enabled = false
            mouseWheel(areaA, 50, 50, 0, -120)
            compare(areaA.wheels, 1, "disabled: the wheel passes")
        }

        function test_target_hover_blocked() {
            filter.target = areaA
            filter.enabled = true
            mouseMove(areaA, 50, 50)
            mouseMove(areaA, 60, 60)
            verify(!areaA.containsMouse, "hover on the target consumed")
            mouseMove(root, 520, 470)
            filter.enabled = false
            mouseMove(areaA, 50, 50)
            mouseMove(areaA, 60, 60)
            verify(areaA.containsMouse, "disabled: hover passes")
        }

        function test_target_touch_blocked() {
            filter.target = touchArea
            filter.enabled = true
            var seq = touchEvent(touchArea)
            seq.press(0, touchArea, 50, 50).commit()
            seq.release(0, touchArea, 50, 50).commit()
            compare(touchArea.presses, 0, "touch on the target consumed")
            filter.enabled = false
            seq.press(0, touchArea, 50, 50).commit()
            seq.release(0, touchArea, 50, 50).commit()
            compare(touchArea.presses, 1, "disabled: the touch passes")
        }

        function test_target_swap() {
            filter.enabled = true
            filter.target = areaA
            filter.target = areaB
            mouseClick(areaA, 50, 50)
            compare(clicksA.count, 1, "the old target is free again")
            mouseClick(areaB, 50, 50)
            compare(clicksB.count, 0, "the new target is blocked")
        }

        function test_target_children_pass() {
            filter.target = areaA
            filter.enabled = true
            mouseClick(child, 25, 25)
            compare(childClicks.count, 1, "the filter is on the target only")
            compare(clicksA.count, 0)
        }

        // --- the item as an overlay ---------------------------------------
        function test_overlay_blocks() {
            overlay.enabled = true
            mouseClick(under, 100, 100)
            compare(underClicks.count, 0, "tap under the blocker")
            mouseWheel(under, 100, 100, 0, -120)
            compare(under.wheels, 0, "wheel under the blocker")
            mouseMove(under, 100, 100)
            mouseMove(under, 110, 110)
            verify(!under.containsMouse, "hover under the blocker")
        }

        function test_overlay_disabled_passes() {
            mouseClick(under, 100, 100)
            compare(underClicks.count, 1)
            mouseWheel(under, 100, 100, 0, -120)
            compare(under.wheels, 1)
        }

        function test_overlay_press_not_stolen() {
            overlay.enabled = true
            mousePress(flick, 270, 300)
            for (var i = 1; i <= 10; ++i)
                mouseMove(flick, 270, 300 - 20 * i)
            mouseRelease(flick, 270, 100)
            compare(flick.contentY, 0, "the Flickable did not take the drag")
            verify(!flick.moving)
        }
    }
}
