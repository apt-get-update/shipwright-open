// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Theme._patternImage and Theme._backgroundMaterial (plugin/cpp/theme.h)
// against Keel's Silica spec, 6-background-gpu.adoc P3 Q8: both exist with
// their change signals; without an ambience pattern _patternImage is Keel's
// glass pattern (GlassItem's default), so KeyboardBackground's glass gets a
// pattern and is not darkened 10 % towards black (a missing pattern samples
// opaque black). Read over black: a channel is the premultiplied value.
import QtQuick
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 200
    height: 200

    Rectangle {
        id: holder
        width: 200
        height: 200
        color: "black"
        KeyboardBackground {
            id: keyboard
            anchors.fill: parent
            color: "#c0c0c0"
            highlightBackgroundColor: "#c0c0c0"
        }
    }

    TestCase {
        name: "KeyboardBackgroundTheme"
        when: windowShown

        function test_theme_properties() {
            verify(Theme.hasOwnProperty("_patternImage"), "_patternImage")
            verify(Theme.hasOwnProperty("_backgroundMaterial"), "_backgroundMaterial")
            compare(String(Theme._patternImage), "qrc:/qt/qml/Sailfish/Silica/ambience/glass-pattern.png")
            compare(Theme._backgroundMaterial, "")
            compare(typeof Theme.patternImageChanged, "function")
            compare(typeof Theme.backgroundMaterialChanged, "function")
        }

        // Grey gradient end points equal (color = highlightBackgroundColor):
        // g = 0.753 everywhere. With Keel's pattern (white specks, mean alpha
        // 0.166) every pixel is at least g x 0.97 (the noise at 3 % darkens by
        // at most that); with no pattern (black) it is at most g x 0.9 + 0.03 = 0.71.
        function test_glass_not_darkened() {
            waitForRendering(holder)
            wait(50)
            var image = grabImage(holder)
            var g = Qt.color("#c0c0c0").g
            var low = 1
            for (var y = 40; y < 72; ++y) {
                for (var x = 40; x < 72; ++x) {
                    var v = image.green(x, y) / 255
                    low = Math.min(low, v)
                }
            }
            verify(low >= g * 0.97 - 0.01, "darkest pixel " + low.toFixed(4) + ", at least " + (g * 0.97).toFixed(4))
        }
    }
}
