// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// TextField and TextArea have Qt 5's line height, a TextArea's wrapped
// paragraphs too (plugin/cpp/private/documentlines.h).
import QtQuick
import QtTest

LineTest {
    id: testCase
    name: "TextLinesEditor"

    readonly property string longText: "Hamburg fonts wrap over many lines here\nand a second paragraph wraps as well"

    function initTestCase() {
        measure()
        silica("Label { }") // loads Keel
    }

    function init() {
        failOnWarning(/.?/)
    }

    function area(size) {
        var item = silica("TextArea { width: 400; label: ''; property int changes; onTextChanged: ++changes }",
                          { "font.pixelSize": size })
        verify(item._editor, "the editor")
        return item
    }

    function test_textField_data() { return sizeRows() }
    function test_textField(data) {
        var field = silica("TextField { width: 600; text: 'Hxg' }", { "font.pixelSize": data.size })
        verify(field._editor, "the editor")
        compare(field._editor.height, heights[data.size])
        compare(field._editor.baselineOffset, ascents[data.size])
    }

    function test_wrapped_data() { return sizeRows() }
    function test_wrapped(data) {
        var item = area(data.size)
        item.text = longText
        var editor = item._editor
        verify(editor.lineCount > 3, "wrapped")
        compare(editor.contentHeight, editor.lineCount * heights[data.size])
        compare(editor.baselineOffset, ascents[data.size])
        // The lines are where they should be, not only the sum.
        compare(editor.positionToRectangle(editor.length).y, (editor.lineCount - 1) * heights[data.size])
        compare(item.changes, 1, "one change for the app")
    }

    function test_fontChange() {
        var item = area(48)
        item.text = longText
        item.font.pixelSize = 60
        verify(item._editor.lineCount > 3)
        compare(item._editor.contentHeight, item._editor.lineCount * heights[60])
        item.font.pixelSize = 30
        compare(item._editor.contentHeight, item._editor.lineCount * heights[30])
        compare(item.text, longText)
        compare(item.changes, 1, "the text did not change")
    }

    function test_typingAndUndo() {
        var item = area(48)
        var editor = item._editor
        item.text = "short"
        compare(editor.canUndo, false, "no step of ours to undo")
        editor.insert(5, "\nmore text that wraps again and again\nyes")
        verify(editor.lineCount > 3)
        compare(editor.contentHeight, editor.lineCount * heights[48])
        verify(editor.canUndo)
        editor.undo()
        compare(item.text, "short")
        compare(editor.canUndo, false)
        compare(editor.contentHeight, heights[48])
        editor.redo()
        compare(editor.contentHeight, editor.lineCount * heights[48])
    }
}
