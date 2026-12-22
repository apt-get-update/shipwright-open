// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// A Silica item's palette inherits from its nearest SilicaControl or Silica
// mouse area ancestor: a plain SilicaItem in between is not a source.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960

    BackgroundItem {
        id: area
        width: 300
        height: 300

        SilicaControl {
            id: control
            width: 200
            height: 100
            palette.highlightColor: "#00ff00"
            Label { id: controlLabel; text: "a" }
        }
        SilicaItem {
            id: plain
            y: 100
            width: 200
            height: 100
            palette.highlightColor: "#ff0000"
            Label { id: plainLabel; text: "b" }
        }
    }

    TestCase {
        name: "PaletteSource"
        when: windowShown

        function test_control_is_a_palette_source() {
            compare(String(controlLabel.palette.highlightColor), "#00ff00")
        }

        function test_plain_item_is_not_a_palette_source() {
            compare(String(plainLabel.palette.highlightColor), String(area.palette.highlightColor))
            verify(String(plainLabel.palette.highlightColor) !== "#ff0000")
        }
    }
}
