// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextEditor.BackgroundStyle numeric values: an app may store or pass the
// number, so they follow Silica's (Underline 0, Filled 1, No 2).
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    TextField { id: field }

    TestCase {
        name: "TextEditorStyle"

        function test_background_style_values() {
            compare(TextEditor.UnderlineBackground, 0)
            compare(TextEditor.FilledBackground, 1)
            compare(TextEditor.NoBackground, 2)
        }

        function test_default_is_underline() {
            compare(field.backgroundStyle, 0)
        }
    }
}
