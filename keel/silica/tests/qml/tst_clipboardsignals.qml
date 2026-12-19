// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clipboard notifies hasText with its own signal, as well as text.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    SignalSpy { id: textSpy; target: Clipboard; signalName: "textChanged" }
    SignalSpy { id: hasTextSpy; target: Clipboard; signalName: "hasTextChanged" }

    TestCase {
        name: "ClipboardSignals"

        function test_has_text_changed() {
            verify(typeof Clipboard.hasTextChanged === "function")
            Clipboard.text = ""
            textSpy.clear()
            hasTextSpy.clear()
            Clipboard.text = "keel"
            verify(textSpy.count > 0)
            verify(hasTextSpy.count > 0)
            verify(Clipboard.hasText)
        }
    }
}
