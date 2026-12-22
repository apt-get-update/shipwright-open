// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// SilicaControl, a SilicaItem that is a control: a focus scope (a plain
// SilicaItem is not), its `highlighted` starts set (false) and follows its
// ancestor only once reset, and it is a highlight source for the items under
// it. Only a SilicaControl or a Silica mouse area (BackgroundItem, Page, ...)
// passes its highlight down: a plain SilicaItem in between is skipped.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    TextField {
        id: elsewhere
        y: 800
        width: 540
    }

    SilicaControl {
        id: control
        width: 100
        height: 100
        Item { id: inControl; focus: true }
    }

    SilicaItem {
        id: item
        y: 100
        width: 100
        height: 100
        Item { id: inItem; focus: true }
    }

    BackgroundItem {
        id: area
        y: 200
        width: 300
        height: 300
        highlighted: false

        SilicaControl {
            id: child
            width: 200
            height: 200
            Label { id: controlLabel; text: "a" }
        }
        SilicaItem {
            id: plain
            y: 200
            width: 200
            height: 50
            highlighted: true
            Label { id: plainLabel; text: "b" }
        }
    }

    MouseArea {
        id: under
        y: 600
        width: 200
        height: 100
    }
    SilicaControl {
        id: over
        y: 600
        width: 200
        height: 100
    }

    TestCase {
        name: "SilicaControl"
        when: windowShown

        function init() {
            area.highlighted = false
            child.highlighted = false
            plain.highlighted = true
        }

        // --- focus scope ---

        function test_control_is_focus_scope() {
            control.forceActiveFocus()
            verify(inControl.activeFocus)
            elsewhere.forceActiveFocus()
            verify(!inControl.activeFocus)
            verify(inControl.focus) // kept inside the control's scope
            control.forceActiveFocus()
            verify(inControl.activeFocus)
        }

        function test_plain_item_is_not_focus_scope() {
            inItem.forceActiveFocus()
            verify(inItem.activeFocus)
            elsewhere.forceActiveFocus()
            verify(!inItem.focus)
        }

        // --- highlighted starts explicit ---

        function test_control_does_not_follow_until_reset() {
            var a = Qt.createQmlObject("import Sailfish.Silica 1.0; BackgroundItem { highlighted: true; "
                                       + "property alias control: c; SilicaControl { id: c } }", root)
            compare(a.highlighted, true)
            compare(a.control.highlighted, false)
            a.control.highlighted = undefined // reset: follows the mouse area now
            compare(a.control.highlighted, true)
            a.highlighted = false
            compare(a.control.highlighted, false)
            a.destroy()
        }

        // --- highlight source ---

        function test_control_passes_highlight_down() {
            child.highlighted = true
            compare(controlLabel.highlighted, true)
            child.highlighted = false
            compare(controlLabel.highlighted, false)
        }

        function test_plain_item_is_not_a_source() {
            compare(plain.highlighted, true)
            compare(plainLabel.highlighted, false) // the mouse area's
            area.highlighted = true
            compare(plainLabel.highlighted, true)
        }

        // --- mouse buttons: accepted, not grabbed ---

        function test_press_passes_through_control() {
            var pressed = false
            under.pressedChanged.connect(function() { if (under.pressed) pressed = true })
            mousePress(over, 50, 50)
            mouseRelease(over, 50, 50)
            verify(pressed)
        }
    }
}
