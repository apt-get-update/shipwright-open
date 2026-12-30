// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// An app's file may declare its own `highlighted`, `palette`, `color`, ... on
// a Silica type, as in Silica: the file loads, the app's property holds the
// app's value, and the Silica items inside follow the item's own highlight
// and palette, not the app's properties.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    TestCase {
        name: "ApiRedeclare"
        when: windowShown

        function init() {
            // Qt 6.10+ warns that the app's property overrides one of the
            // base's (as it does for Qt Quick's own); that is not an error.
            failOnWarning(/Final member|FINAL property|TypeError|ReferenceError|Unable to assign/)
        }

        function make(body) {
            var o = createTemporaryQmlObject("import QtQuick 2.6\nimport Sailfish.Silica 1.0\n" + body, root)
            verify(o, body)
            return o
        }

        function test_declares_data() {
            var rows = []
            var types = ["SilicaItem", "SilicaControl", "Label", "BackgroundItem", "ListItem", "Button",
                         "Icon", "HighlightImage", "TextField", "PagedView"]
            for (var i = 0; i < types.length; ++i) {
                rows.push({ tag: types[i] + ".highlighted", type: types[i], name: "highlighted",
                            declaration: "property string highlighted: 'app'", value: "app" })
                rows.push({ tag: types[i] + ".palette", type: types[i], name: "palette",
                            declaration: "property string palette: 'app'", value: "app" })
            }
            var image = ["color", "highlightColor", "colorWeight", "monochromeWeight"]
            for (i = 0; i < image.length; ++i)
                rows.push({ tag: "Icon." + image[i], type: "Icon", name: image[i],
                            declaration: "property string " + image[i] + ": 'app'", value: "app" })
            return rows
        }

        function test_declares(data) {
            var o = make(data.type + " { " + data.declaration + " }")
            verify(o[data.name] !== undefined)
            compare(o[data.name], data.value)
        }

        // The app's `highlighted` is the app's: a Label inside follows the
        // item's own.
        function test_childFollowsTheItem() {
            var o = make("BackgroundItem { id: item; property bool highlighted: true;"
                         + " property Item label: Label { parent: item } }")
            compare(o.highlighted, true)
            compare(o.label.highlighted, false)
            // Pressing highlights the item itself, and so the label.
            o.width = 200
            o.height = 100
            o.highlighted = false
            wait(20)
            mousePress(o, 100, 50)
            tryCompare(o.label, "highlighted", true)
            compare(o.highlighted, false)
            mouseRelease(o, 100, 50)
            tryCompare(o.label, "highlighted", false)
        }

        function test_childKeepsTheItemsPalette() {
            var o = make("SilicaControl { id: item; property color palette: '#00ff00';"
                         + " property Item label: Label { parent: item } }")
            verify(o.label.palette !== undefined)
            verify(Qt.colorEqual(o.label.palette.primaryColor, Theme.primaryColor))
            verify(Qt.colorEqual(o.label.palette.highlightColor, Theme.highlightColor))
        }
    }
}
