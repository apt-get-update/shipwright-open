// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PulleyMenuLogic's `active` and dragDistance, as in Silica:
//  - the logic alone sets the menu's `active`, on contentY changes only:
//    wanted while the menu is enabled and visible and contentY is past the
//    inactive position on the menu side (push-up: and its content column
//    has some height); on only while the view is dragged, off as soon as it
//    is not wanted; moving / movementEnded play no part;
//  - the window filter (release point for outOfBounds) is there only while
//    the logic has the menu active;
//  - dragDistance: abs(contentY - _inactivePosition) while active, else 0;
//    dragDistanceChanged with each change while active and with the one
//    that ends it.
// The logic looks the properties it reads up once per flickable: a new
// flickable of another type is read through its own properties.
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
        property real contentY: 0
        property real verticalVelocity: 0
        property real flickDeceleration: 1500
        property bool moving: false
        property bool dragging: false
        property real contentHeight: 3000
        anchors.fill: parent
    }
    Flickable {
        id: realView
        anchors.fill: parent
        contentHeight: 3000
        interactive: false
    }
    Item { id: column; height: 100 }
    Item {
        id: menu
        property real _inactivePosition: 0
        property real _finalPosition: -200
        property real _snapThreshold: 80
        property real _snapCalculationVelocity: 1000
        property bool active: false
        property bool _activationPermitted: true
        property bool _activationInhibited: false
        property Item _contentColumn: column
        Private.PulleyMenuLogic {
            id: logic
            pullDownType: true
            flickable: view
        }
    }

    SignalSpy { id: spy; target: logic; signalName: "dragDistanceChanged" }

    TestCase {
        name: "PulleyActiveAndDragDistance"
        when: windowShown

        function init() {
            logic.flickable = view
            logic.pullDownType = true
            menu._inactivePosition = 0
            menu.enabled = true
            menu.visible = true
            column.height = 100
            view.dragging = false
            view.moving = false
            view.contentY = 0
            menu.active = false
            menu._activationInhibited = false
            spy.clear()
        }

        function dragTo(y) {
            view.dragging = true
            view.contentY = y
        }

        // --- active --------------------------------------------------------
        function test_dragIntoTheMenuActivates() {
            dragTo(-30)
            verify(menu.active)
        }

        // A flick or an animation into the menu area never opens it.
        function test_noActivationWithoutDrag() {
            view.moving = true
            view.contentY = -30
            verify(!menu.active)
            compare(logic.dragDistance, 0)
        }

        function test_disabledOrHiddenMenuStaysShut() {
            menu.enabled = false
            dragTo(-30)
            verify(!menu.active)
            view.contentY = 0
            menu.enabled = true
            menu.visible = false
            view.contentY = -30
            verify(!menu.active)
        }

        // Off as soon as it is not wanted, dragged or not.
        function test_backAtTheRestDeactivatesWhileDragging() {
            dragTo(-30)
            verify(menu.active)
            view.contentY = 0
            verify(!menu.active, "contentY at the rest: not wanted")
        }

        function test_disablingDeactivatesOnTheNextChange() {
            dragTo(-30)
            menu.enabled = false
            verify(menu.active, "no contentY change yet")
            view.contentY = -31
            verify(!menu.active)
        }

        // Moving / movementEnded play no part: a menu at rest a hair inside
        // stays active when the view stops.
        function test_stopIsNotAChange() {
            dragTo(-30)
            view.dragging = false
            view.moving = true
            view.contentY = -0.2
            view.moving = false
            verify(menu.active, "no contentY change: active as it was")
        }

        function test_pushUp() {
            logic.pullDownType = false
            menu._inactivePosition = 2000
            view.contentY = 2000
            dragTo(2030)
            verify(menu.active)
            compare(logic.dragDistance, 30)
            view.contentY = 1999
            verify(!menu.active)
        }

        function test_pushUpEmptyColumnStaysShut() {
            logic.pullDownType = false
            menu._inactivePosition = 2000
            view.contentY = 2000
            column.height = 0
            dragTo(2030)
            verify(!menu.active)
        }

        // --- window filter -------------------------------------------------
        function releaseAt(y) {
            mousePress(root, 270, 480)
            mouseMove(root, 270, y)
            mouseRelease(root, 270, y)
        }

        function test_releasePointOnlyWhileActive() {
            dragTo(-30)
            view.dragging = false
            releaseAt(500)
            verify(!logic.outOfBounds())
            releaseAt(955)
            verify(logic.outOfBounds(), "active: the release is recorded")
            releaseAt(500)
            verify(!logic.outOfBounds())
            view.contentY = 0 // deactivates, unregisters
            verify(!menu.active)
            releaseAt(955)
            verify(!logic.outOfBounds(), "inactive: the release is not recorded")
        }

        // --- dragDistance --------------------------------------------------
        function test_zeroWhileInactive() {
            view.contentY = -30
            compare(logic.dragDistance, 0)
            view.contentY = -80
            compare(logic.dragDistance, 0)
            compare(spy.count, 0)
        }

        function test_distanceWhileActive() {
            dragTo(-30)
            compare(logic.dragDistance, 30)
            verify(spy.count > 0)
            view.contentY = -50
            compare(logic.dragDistance, 50)
            var n = spy.count
            view.contentY = 0 // ends it
            compare(spy.count, n + 1, "signalled on the change that deactivates")
            compare(logic.dragDistance, 0)
            view.contentY = 10
            compare(spy.count, n + 1)
        }

        // The cached property lookups follow a new flickable.
        function test_newFlickable() {
            dragTo(-30)
            compare(logic.dragDistance, 30)
            realView.contentY = -45
            logic.flickable = realView
            compare(logic.dragDistance, 45)
            realView.contentY = -60
            compare(logic.dragDistance, 60)
            logic.flickable = view
            compare(logic.dragDistance, 30)
        }
    }
}
