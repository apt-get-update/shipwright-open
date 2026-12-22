// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Setting Clipboard.text to an empty string clears the clipboard, as in
// Silica: nothing is left to paste (an empty text would still be pasteable
// data).
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    TextEdit { id: edit; width: 200; height: 50 }

    TestCase {
        name: "ClipboardClear"
        when: windowShown

        function test_empty_text_clears() {
            Clipboard.text = "keel"
            compare(Clipboard.text, "keel")
            tryVerify(function() { return edit.canPaste }, 1000, "text to paste")
            Clipboard.text = ""
            compare(Clipboard.text, "")
            verify(!Clipboard.hasText)
            tryVerify(function() { return !edit.canPaste }, 1000, "nothing left to paste")
        }
    }
}
