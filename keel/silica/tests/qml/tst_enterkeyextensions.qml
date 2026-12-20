// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// EnterKey stores its configuration in the editor's input-method extensions
// (`__inputMethodExtensions`): enterKeyIconSource, enterKeyText,
// enterKeyEnabled, enterKeyHighlighted. That map is what the keyboard reads.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    Column {
        width: parent.width
        TextField {
            id: field
            EnterKey.iconSource: "image://theme/icon-m-enter-next"
            EnterKey.text: "Next"
        }
        TextArea {
            id: area
            width: parent.width
            EnterKey.enabled: false
            EnterKey.highlighted: true
        }
    }

    TestCase {
        name: "EnterKeyExtensions"
        when: windowShown

        function extensions(item) {
            return item._editor.__inputMethodExtensions
        }

        function test_declared_values_are_in_the_map() {
            tryCompare(extensions(field), "enterKeyText", "Next")
            compare(String(extensions(field).enterKeyIconSource), "image://theme/icon-m-enter-next")
            tryCompare(extensions(area), "enterKeyEnabled", false)
            compare(extensions(area).enterKeyHighlighted, true)
        }

        function test_setters_update_the_map() {
            var key = KeelEnterKeyHelper.attachedTo(field)
            key.text = "Go"
            compare(extensions(field).enterKeyText, "Go")
            key.enabled = false
            compare(extensions(field).enterKeyEnabled, false)
            key.enabled = true
            compare(extensions(field).enterKeyEnabled, true)
            key.highlighted = true
            compare(extensions(field).enterKeyHighlighted, true)
            key.iconSource = "image://theme/icon-m-enter-accept"
            compare(String(extensions(field).enterKeyIconSource), "image://theme/icon-m-enter-accept")
            // Other keys of the map are kept.
            compare(extensions(field).enterKeyText, "Go")
        }
    }
}
