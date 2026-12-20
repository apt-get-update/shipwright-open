// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PreeditText.text: setting it without a target editor warns (no crash) and
// changes nothing; with an editor it sets the editor's text.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica.private 1.0

Item {
    width: 200
    height: 100

    TextInput {
        id: editor
        width: parent.width
        PreeditText { id: preedit }
    }

    Component {
        id: lonely
        PreeditText {}
    }

    TestCase {
        name: "PreeditTextSet"
        when: windowShown

        function test_set_without_editor_warns() {
            var p = lonely.createObject(null)
            verify(p)
            ignoreWarning(/setting text property without target editor/)
            p.text = "abc"
            compare(p.text, "")
            p.destroy()
        }

        function test_set_with_editor() {
            preedit.text = "hello"
            compare(editor.text, "hello")
            compare(preedit.text, "hello")
        }
    }
}
