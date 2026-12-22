// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextBaseItem (Sailfish.Silica.private), the native base of TextField and
// TextArea: a Silica control (palette and `highlighted` from the base,
// `highlighted` set (false) until reset to its source's: the nearest
// SilicaControl or Silica mouse area), `horizontalAlignment`
// explicit once set and implicit again after a reset (the value is kept),
// setImplicitHorizontalAlignment() only while it is implicit, and the
// focus of the wrapped editor kept inside the item.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    width: 540
    height: 960

    SilicaControl {
        id: ancestor
        width: 540
        height: 200

        Private.TextBaseItem {
            id: base
            width: 300
            height: 100
            _editor: editor

            TextInput {
                id: editor
                property var __inputMethodExtensions: ({ "other": 1 })
                anchors.fill: parent
                focus: true
            }
        }
    }

    TextField {
        id: other
        y: 300
        width: 540
    }

    SignalSpy { id: alignSpy; target: base; signalName: "horizontalAlignmentChanged" }
    SignalSpy { id: explicitSpy; target: base; signalName: "explicitHorizontalAlignmentChanged" }

    TestCase {
        name: "TextBaseItem"
        when: windowShown

        function init() {
            try {
                base.horizontalAlignment = undefined // reset: implicit again
            } catch (e) {
                // no reset: the case itself reports it
            }
            base.setImplicitHorizontalAlignment(TextInput.AlignLeft)
            alignSpy.clear()
            explicitSpy.clear()
        }

        // --- Control base: palette and highlighted ---

        function test_palette_from_base() {
            verify(base.palette !== null && base.palette !== undefined)
            compare(base.__keel_silica_style, true)
            compare(typeof base.palette.highlightColor, "object")
        }

        function test_highlighted_set_until_reset_then_follows_source() {
            ancestor.highlighted = true
            compare(base.highlighted, false) // a control starts set
            base.highlighted = undefined // reset
            compare(base.highlighted, true)
            ancestor.highlighted = false
            compare(base.highlighted, false)
            base.highlighted = true
            compare(base.highlighted, true)
            ancestor.highlighted = true
            base.highlighted = undefined
            compare(base.highlighted, true)
        }

        // --- horizontalAlignment: explicit / implicit / reset ---

        function test_set_same_value_marks_explicit_only() {
            compare(base.explicitHorizontalAlignment, false)
            base.horizontalAlignment = TextInput.AlignLeft
            compare(base.explicitHorizontalAlignment, true)
            compare(alignSpy.count, 0)
            compare(explicitSpy.count, 1)
            base.horizontalAlignment = TextInput.AlignLeft
            compare(alignSpy.count, 0)
            compare(explicitSpy.count, 1)
        }

        function test_set_new_value_emits_both_then_value_only() {
            base.horizontalAlignment = TextInput.AlignRight
            compare(base.horizontalAlignment, TextInput.AlignRight)
            compare(base.explicitHorizontalAlignment, true)
            compare(alignSpy.count, 1)
            compare(explicitSpy.count, 1)
            base.horizontalAlignment = TextInput.AlignHCenter
            compare(alignSpy.count, 2)
            compare(explicitSpy.count, 1)
        }

        function test_reset_clears_explicit_keeps_value() {
            base.horizontalAlignment = TextInput.AlignRight
            alignSpy.clear()
            explicitSpy.clear()
            base.horizontalAlignment = undefined
            compare(base.explicitHorizontalAlignment, false)
            compare(base.horizontalAlignment, TextInput.AlignRight)
            compare(explicitSpy.count, 1)
            compare(alignSpy.count, 0)
        }

        function test_reset_when_not_explicit_emits_nothing() {
            compare(base.explicitHorizontalAlignment, false)
            base.horizontalAlignment = undefined
            compare(explicitSpy.count, 0)
            compare(alignSpy.count, 0)
        }

        function test_implicit_applies_only_while_not_explicit() {
            base.setImplicitHorizontalAlignment(TextInput.AlignRight)
            compare(base.horizontalAlignment, TextInput.AlignRight)
            compare(base.explicitHorizontalAlignment, false)
            compare(alignSpy.count, 1)
            compare(explicitSpy.count, 0)
            base.horizontalAlignment = TextInput.AlignHCenter
            base.setImplicitHorizontalAlignment(TextInput.AlignLeft)
            compare(base.horizontalAlignment, TextInput.AlignHCenter)
            base.horizontalAlignment = undefined
            base.setImplicitHorizontalAlignment(TextInput.AlignLeft)
            compare(base.horizontalAlignment, TextInput.AlignLeft)
        }

        // --- keyboard palette through the editor's extensions ---

        function test_keyboard_palette_polished_into_extensions() {
            base._keyboardPalette = "{\"colorScheme\":1}"
            tryVerify(function() { return editor.__inputMethodExtensions.keyboardPalette === "{\"colorScheme\":1}" })
            compare(editor.__inputMethodExtensions.other, 1)
            base._keyboardPalette = ""
            tryVerify(function() { return !("keyboardPalette" in editor.__inputMethodExtensions) })
            compare(editor.__inputMethodExtensions.other, 1)
        }

        // --- focus stays inside the item (focus scope) ---

        function test_editor_focus_kept_inside() {
            editor.forceActiveFocus()
            verify(editor.activeFocus)
            verify(base.activeFocus)
            other.forceActiveFocus()
            verify(!editor.activeFocus)
            verify(editor.focus) // kept inside the item's scope
            base.forceActiveFocus()
            verify(editor.activeFocus)
            base.focus = false
            verify(!editor.activeFocus)
        }
    }
}
