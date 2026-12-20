// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextBaseItem passes `_keyboardPalette` to the keyboard through the editor's
// input-method extensions: a non-empty palette is written under
// "keyboardPalette", an empty one removes the key; other keys are kept.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    TextField {
        id: field
        width: parent.width
        EnterKey.text: "Go"
    }

    TestCase {
        name: "KeyboardPalette"
        when: windowShown

        function extensions() {
            return field._editor.__inputMethodExtensions
        }

        // The field's own palette, whatever it is on this host, is passed on.
        function test_initial_palette_passed_on() {
            verify(extensions() !== undefined)
            if (field._keyboardPalette === "")
                verify(!("keyboardPalette" in extensions()))
            else
                tryVerify(function() { return extensions().keyboardPalette === field._keyboardPalette })
        }

        function test_palette_written_and_removed() {
            var palette = JSON.stringify({ "colorScheme": 1, "highlightColor": "#ff0000" })
            field._keyboardPalette = palette
            tryVerify(function() { return extensions().keyboardPalette === palette })
            compare(extensions().enterKeyText, "Go")
            field._keyboardPalette = ""
            tryVerify(function() { return !("keyboardPalette" in extensions()) })
            compare(extensions().enterKeyText, "Go")
        }
    }
}
