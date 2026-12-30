// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Separator as a Silica item: Silica's palette, `highlighted` following the
// item it is in, no width of its own, and the same line as before.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Rectangle { anchors.fill: parent; color: "black" }

    Separator { id: bare; color: "#00ff00" }

    SilicaControl {
        id: control
        width: 400
        height: 100
        palette.highlightColor: "#ff0000"

        Separator {
            id: line
            y: 20
            width: 400
            height: 10
            color: palette.highlightColor
        }
        Separator {
            id: centred
            y: 40
            width: 400
            height: 10
            color: "#ffffff"
            horizontalAlignment: Qt.AlignHCenter
        }
    }

    TestCase {
        name: "AppSeparator"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function cleanup() {
            control.highlighted = false
        }

        function test_palette() {
            verify(bare.palette.primaryColor !== undefined)
            compare(String(bare.palette.primaryColor), String(Theme.primaryColor))
            compare(bare.palette.colorScheme, Theme.colorScheme)
            // The palette of the control it is in.
            compare(String(line.palette.highlightColor), "#ff0000")
            compare(String(line.color), "#ff0000")
        }

        function test_highlighted() {
            verify(line.highlighted !== undefined)
            compare(line.highlighted, false)
            control.highlighted = true
            compare(line.highlighted, true)
            line.highlighted = false
            compare(line.highlighted, false)
            line.highlighted = undefined // reset: the control's again
            compare(line.highlighted, true)
        }

        function test_size() {
            compare(bare.width, 0)
            compare(bare.implicitHeight, 2)
            compare(bare.height, 2)
        }

        function test_colors() {
            verify(Qt.colorEqual(bare.primaryColor, Theme.rgba("#00ff00", Theme.opacityHigh)))
            verify(Qt.colorEqual(bare.secondaryColor, Theme.rgba("#00ff00", 0.0)))
        }

        function test_line() {
            var img = grabImage(root)
            // From the left end, fading to the right.
            var left = img.red(4, 25)
            verify(left > 100, "left " + left)
            verify(img.red(200, 25) < left && img.red(200, 25) > img.red(390, 25))
            verify(img.red(396, 25) < 10)
            // Centred: brightest in the middle.
            verify(img.red(200, 45) > 100)
            verify(img.red(4, 45) < 10 && img.red(396, 45) < 10)
        }
    }
}
