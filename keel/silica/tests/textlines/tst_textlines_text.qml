// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Every text in Silica's font has Qt 5's line height and baseline: the
// ascent and the descent each rounded up (plugin/cpp/linemetrics.h).
import QtQuick
import QtTest

LineTest {
    id: testCase
    name: "TextLines"

    Component {
        id: plainText
        Text { font.family: testCase.family; text: "Hxg" }
    }
    Component {
        id: textInput
        TextInput { font.family: testCase.family; text: "Hxg" }
    }
    Component {
        id: textEdit
        TextEdit { font.family: testCase.family; text: "Hxg" }
    }
    Component {
        id: fontMetrics
        FontMetrics { font.family: testCase.family }
    }

    function initTestCase() {
        measure()
        silica("Label { }") // loads Keel
    }

    function init() {
        failOnWarning(/.?/)
    }

    function check(item, size, lines, what) {
        compare(item.implicitHeight, lines * heights[size], what + ": height")
        compare(item.baselineOffset, ascents[size], what + ": baseline")
    }

    function test_lines_data() { return sizeRows() }
    function test_lines(data) {
        var font = Qt.font({ family: family, pixelSize: data.size })
        check(createTemporaryObject(plainText, testCase, { font: font }), data.size, 1, "Text")
        check(createTemporaryObject(plainText, testCase, { font: font, text: "" }), data.size, 1, "empty Text")
        check(createTemporaryObject(plainText, testCase, { font: font, text: "Hxg\nHxg\nHxg" }), data.size, 3, "3 lines")
        check(createTemporaryObject(plainText, testCase, { font: font, textFormat: Text.StyledText,
                                                           text: "Hxg<br>H<b>x</b>g" }), data.size, 2, "StyledText")
        check(createTemporaryObject(plainText, testCase, { font: font, textFormat: Text.RichText }), data.size, 1, "RichText")
        check(createTemporaryObject(textInput, testCase, { font: font }), data.size, 1, "TextInput")
        check(createTemporaryObject(textEdit, testCase, { font: font }), data.size, 1, "TextEdit")
        check(createTemporaryObject(textEdit, testCase, { font: font, text: "Hxg\nHxg\nHxg" }), data.size, 3, "TextEdit, 3 paragraphs")
        check(silica("Label { text: 'Hxg\\nHxg' }", { "font.pixelSize": data.size }), data.size, 2, "Label")
        var fm = createTemporaryObject(fontMetrics, testCase, { font: font })
        compare(fm.height, heights[data.size], "FontMetrics")
        compare(fm.ascent, ascents[data.size], "FontMetrics' ascent")
    }

    function test_bold() {
        var label = silica("Label { text: 'Hxg'; font.bold: true; font.pixelSize: 48 }")
        compare(label.implicitHeight % 1, 0)
        compare(label.baselineOffset % 1, 0)
    }

    // What an app reads and sets is Qt's.
    function test_lineHeight() {
        var h = heights[48]
        var label = silica("Label { text: 'Hxg\\nHxg\\nHxg'; font.pixelSize: 48 }")
        compare(label.lineHeight, 1.0)
        compare(label.lineHeightMode, Text.ProportionalHeight)
        label.lineHeight = 1.5
        compare(label.implicitHeight, 3 * 1.5 * h)
        label.lineHeightMode = Text.FixedHeight
        label.lineHeight = h + 20
        compare(label.implicitHeight, 3 * (h + 20))
    }

    function test_elideAndAlign() {
        var h = heights[48]
        var long = "Hamburg fonts wrap over many lines here and go on for a while"
        var label = silica("Label { width: 400; wrapMode: Text.Wrap; elide: Text.ElideRight; font.pixelSize: 48 }",
                           { text: long })
        verify(label.lineCount > 3)
        compare(label.implicitHeight, label.lineCount * h)
        // Room for two whole lines and all but a pixel of the third.
        label.height = 3 * h - 1
        compare(label.lineCount, 2)
        verify(label.truncated)
        compare(label.contentHeight, 2 * h)
        label.height = 3 * h
        compare(label.lineCount, 3)
        compare(label.contentHeight, 3 * h)
        label.height = 4 * h
        label.text = "Hxg"
        compare(label.baselineOffset, ascents[48], "top")
        label.verticalAlignment = Text.AlignBottom
        compare(label.baselineOffset, 3 * h + ascents[48], "bottom")
        label.verticalAlignment = Text.AlignVCenter
        compare(label.baselineOffset, 1.5 * h + ascents[48], "centre")
    }

    // One height change, not one per correction.
    function test_oneChange() {
        var label = silica("Label { property int changes; onImplicitHeightChanged: ++changes; text: 'Hxg'; font.pixelSize: 48 }")
        compare(label.implicitHeight, heights[48]) // from here on Qt tells once
        label.changes = 0
        label.text = "Hxg\nHxg"
        compare(label.implicitHeight, 2 * heights[48])
        compare(label.changes, 1)
    }
}
