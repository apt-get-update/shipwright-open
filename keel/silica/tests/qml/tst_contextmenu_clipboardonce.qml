// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clipboard notifies each change once: textChanged and hasTextChanged come
// from the clipboard's dataChanged only, as in Silica, not a second time from
// the text setter. Setting the same text again still writes the clipboard
// (Silica has no equal-text shortcut), so it notifies once too.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    SignalSpy { id: textSpy; target: Clipboard; signalName: "textChanged" }
    SignalSpy { id: hasTextSpy; target: Clipboard; signalName: "hasTextChanged" }

    TestCase {
        name: "ContextMenuClipboardOnce"

        function init() {
            Clipboard.text = ""
            textSpy.clear()
            hasTextSpy.clear()
        }

        function test_set_text_notifies_once() {
            Clipboard.text = "keel"
            compare(textSpy.count, 1, "textChanged once")
            compare(hasTextSpy.count, 1, "hasTextChanged once")
            compare(Clipboard.text, "keel")
            verify(Clipboard.hasText)
        }

        function test_clear_notifies_once() {
            Clipboard.text = "keel"
            textSpy.clear()
            hasTextSpy.clear()
            Clipboard.text = ""
            compare(textSpy.count, 1, "textChanged once")
            compare(hasTextSpy.count, 1, "hasTextChanged once")
            verify(!Clipboard.hasText)
        }

        function test_same_text_written_again() {
            Clipboard.text = "keel"
            textSpy.clear()
            hasTextSpy.clear()
            Clipboard.text = "keel"
            compare(textSpy.count, 1, "the clipboard is written again")
            compare(hasTextSpy.count, 1)
        }
    }
}
