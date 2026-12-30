// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A Label's rich text has Qt 5's line height from line to line
// (plugin/cpp/private/documentlines.h).
import QtQuick
import QtTest

LineTest {
    id: testCase
    name: "TextLinesRich"

    readonly property string rich: "Hxg<br>H<b>x</b>g<br>Hxg<br>Hxg"

    function initTestCase() {
        measure()
        silica("Label { }") // loads Keel
    }

    function init() {
        failOnWarning(/.?/)
    }

    function test_rich_data() { return sizeRows() }
    function test_rich(data) {
        var label = silica("Label { textFormat: Text.RichText }", { text: rich, "font.pixelSize": data.size })
        compare(label.implicitHeight, 4 * heights[data.size])
        compare(label.baselineOffset, ascents[data.size])
        compare(label.lineHeight, 1.0)
        compare(label.lineHeightMode, Text.ProportionalHeight)
    }

    function test_changes() {
        var label = silica("Label { textFormat: Text.RichText; font.pixelSize: 48; property var seen: [];"
                           + " onImplicitHeightChanged: seen.push(implicitHeight) }", { text: "Hxg" })
        label.seen = []
        label.text = rich
        compare(label.seen, [4 * heights[48]], "one change")
        label.font.pixelSize = 60
        compare(label.implicitHeight, 4 * heights[60])
    }

    // Rich only after it was made.
    function test_later() {
        var label = silica("Label { font.pixelSize: 48; text: 'Hxg' }")
        label.textFormat = Text.RichText
        label.text = rich
        tryCompare(label, "implicitHeight", 4 * heights[48])
    }

    // A line height of the app's or of the text's stays.
    function test_ownLineHeight() {
        var h = heights[48]
        var label = silica("Label { textFormat: Text.RichText; font.pixelSize: 48; lineHeightMode: Text.FixedHeight;"
                           + " lineHeight: 100 }", { text: rich })
        compare(label.contentHeight, 400)
        label = silica("Label { textFormat: Text.RichText; font.pixelSize: 48 }",
                       { text: "<p style='line-height:200%; margin:0'>Hxg<br>Hxg</p>" })
        verify(label.implicitHeight > 3 * h)
    }
}
