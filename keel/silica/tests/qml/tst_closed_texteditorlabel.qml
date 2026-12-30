// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextEditorLabel, the label under a text field: a type of the public
// module, aligned as its field when the field's alignment is set.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Column {
        width: parent.width

        TextField {
            id: right
            label: "Amount"
            text: "12"
            horizontalAlignment: TextInput.AlignRight
        }
        TextField {
            id: plain
            label: "Name"
            text: "x"
        }
        TextArea {
            id: area
            label: "Notes"
            text: "y"
            horizontalAlignment: TextEdit.AlignHCenter
        }
        Loader { id: own; width: parent.width }
    }

    TestCase {
        name: "ClosedTextEditorLabel"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
        }

        function test_public_type() {
            own.source = "data/ClosedOwnLabel.qml"
            compare(own.status, Loader.Ready)
            var label = own.item._labelItem
            verify(label)
            compare(label.objectName, "ownLabel")
            compare(label.text, "Own")
            compare(label.font.pixelSize, Theme.fontSizeSmall)
        }

        function test_alignment() {
            verify(right._labelItem)
            compare(right._labelItem.horizontalAlignment, Text.AlignRight)
            compare(area._labelItem.horizontalAlignment, Text.AlignHCenter)
            compare(plain._labelItem.horizontalAlignment, Text.AlignLeft)
            // Live, and back to the text's own.
            plain.horizontalAlignment = TextInput.AlignHCenter
            compare(plain._labelItem.horizontalAlignment, Text.AlignHCenter)
            plain.horizontalAlignment = undefined
            compare(plain._labelItem.horizontalAlignment, Text.AlignLeft)
        }

        function test_colour() {
            var label = plain._labelItem
            compare(label.color, Theme.secondaryColor)
            plain.forceActiveFocus()
            compare(label.color, Theme.secondaryHighlightColor)
            plain.focus = false
            root.forceActiveFocus()
            compare(label.color, Theme.secondaryColor)
            // A highlight of the label's own counts.
            label.highlighted = true
            compare(label.color, Theme.secondaryHighlightColor)
            label.highlighted = undefined
            compare(label.color, Theme.secondaryColor)
        }

        function test_hidden_on_an_empty_field() {
            var label = plain._labelItem
            plain.text = ""
            tryCompare(label, "opacity", 0)
            plain.text = "z"
            verify(label.opacity < 1, "fades")
            tryCompare(label, "opacity", 1)
        }

        function test_needs_an_editor() {
            ignoreWarning(/TextEditorLabel: set editor/)
            var component = Qt.createComponent("data/ClosedLoneLabel.qml")
            compare(component.status, Component.Ready, component.errorString())
            var label = component.createObject(root)
            verify(label)
            compare(label.text, "")
            compare(label.color, Theme.secondaryColor)
            compare(label.opacity, 1)
            label.destroy()
        }
    }
}
