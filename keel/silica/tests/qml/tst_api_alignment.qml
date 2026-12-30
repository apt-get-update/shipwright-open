// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// The text fields name their alignments themselves, as in Silica:
// TextField.AlignHCenter is TextInput.AlignHCenter. And an app's file may
// declare its own horizontalAlignment on one.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Column {
        width: parent.width
        TextField { id: field; width: parent.width; text: "a"; horizontalAlignment: TextField.AlignHCenter }
        TextArea { id: area; width: parent.width; text: "a"; horizontalAlignment: TextArea.AlignRight }
    }

    TestCase {
        name: "ApiAlignment"
        when: windowShown

        function init() {
            failOnWarning(/Final member|FINAL property|TypeError|ReferenceError|Unable to assign/)
        }

        function test_values_data() {
            return [
                { tag: "TextField", type: TextField },
                { tag: "TextArea", type: TextArea },
                { tag: "SearchField", type: SearchField },
                { tag: "PasswordField", type: PasswordField }
            ]
        }

        function test_values(data) {
            verify(data.type.AlignLeft !== undefined)
            compare(data.type.AlignLeft, 1)
            compare(data.type.AlignRight, 2)
            compare(data.type.AlignHCenter, 4)
        }

        function test_used() {
            compare(field.horizontalAlignment, TextInput.AlignHCenter)
            compare(field._editor.horizontalAlignment, TextInput.AlignHCenter)
            compare(area._editor.horizontalAlignment, TextEdit.AlignRight)
        }

        function test_declares_data() {
            return [
                { tag: "horizontalAlignment" },
                { tag: "explicitHorizontalAlignment" },
                { tag: "_keyboardPalette" }
            ]
        }

        function test_declares(data) {
            var o = createTemporaryQmlObject("import QtQuick 2.6\nimport Sailfish.Silica 1.0\n"
                                             + "TextArea { property string " + data.tag + ": 'app' }", root)
            verify(o)
            verify(o[data.tag] !== undefined)
            compare(o[data.tag], "app")
        }
    }
}
