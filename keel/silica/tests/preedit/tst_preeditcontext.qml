// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PreeditText reads the uncommitted text from the platform input context's
// `preedit` property (here the fake context, fakeinputcontext.cpp, holding
// "XY"), spliced in at the cursor while the editor has active focus, and
// re-emits textChanged() on the context's preeditChanged().
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica.private 1.0

Item {
    width: 200
    height: 100

    TextInput {
        id: editor
        width: parent.width
        text: "ab"
        PreeditText { id: preedit }
    }
    TextInput {
        id: other
        y: 50
        width: parent.width
    }

    SignalSpy { id: textSpy; target: preedit; signalName: "textChanged" }

    TestCase {
        name: "PreeditContext"
        when: windowShown

        function init() {
            Qt.inputMethod.invokeAction(0, 0)   // the fake's preedit is "XY"
        }

        function test_reads_context_preedit() {
            other.forceActiveFocus()
            compare(preedit.text, "ab")
            editor.forceActiveFocus()
            editor.cursorPosition = 1
            // The editor itself has no preedit: it comes from the context.
            compare(editor.preeditText, "")
            compare(preedit.text, "aXYb")
            other.forceActiveFocus()
            compare(preedit.text, "ab")
        }

        function test_context_preedit_changed() {
            editor.forceActiveFocus()
            editor.cursorPosition = 2
            compare(preedit.text, "abXY")
            textSpy.clear()
            Qt.inputMethod.invokeAction(1, 0)   // the fake's preedit becomes "Z"
            verify(textSpy.count >= 1)
            compare(preedit.text, "abZ")
        }
    }
}
