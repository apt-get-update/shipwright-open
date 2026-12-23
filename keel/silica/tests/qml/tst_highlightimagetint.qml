// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// HighlightImageBase's tint (plugin/cpp/private/highlightimage.cpp) against
// the look spec (design/silica-spec/3-look.adoc, HighlightImageBase):
// defaults colorWeight 0.4, monochromeWeight 1.0, color transparent and not
// set, highlightColor white; tinted only while highlighted or once color is
// set (reset by undefined); per pixel m = mean |2c - 1| over r, g, b,
// w = colorWeight (1 - m) + monochromeWeight m, output
// ((1 - w) p + w T a) x opacity. Probed over black on a 5 x 1 image (white,
// black, mid-grey 128, (0, 128, 255), white at alpha 128) drawn 10 px per
// pixel: on the software scene graph in keel_silica_qml, on OpenGL in
// keel_silica_highlightimage_gl.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0  // the tint's shaders are in its resources
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 200
    height: 200

    readonly property url probe: Qt.resolvedUrl("data/tint-probe.png")

    Rectangle {
        id: holder
        width: 50
        height: 10
        color: "black"
        Private.HighlightImageBase {
            id: image
            anchors.fill: parent
            source: root.probe
            smooth: false
        }
    }

    Rectangle {
        id: defaultsHolder
        y: 20
        width: 50
        height: 10
        color: "black"
        Private.HighlightImageBase {
            id: plain
            anchors.fill: parent
            source: root.probe
            smooth: false
        }
    }

    SignalSpy { id: spy }

    TestCase {
        name: "HighlightImageTint"
        when: windowShown

        function init() {
            image.color = undefined
            image.highlighted = false
            image.highlightColor = "white"
            image.colorWeight = 0.4
            image.monochromeWeight = 1.0
            image.opacity = 1.0
            tryCompare(image, "status", Image.Ready)
        }

        // The five probe pixels over black, as 0-255 levels [r, g, b].
        function levels(item) {
            var grab = grabImage(item)
            var out = []
            for (var i = 0; i < 5; ++i) {
                var c = grab.pixel(i * 10 + 5, 5)
                out.push([Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)])
            }
            return out
        }

        // The spec's blend, over black, for tint t = [r, g, b, a] (0-1).
        function expected(t, colorWeight, monochromeWeight, opacity) {
            var px = [[1, 1, 1, 1], [0, 0, 0, 1], [128 / 255, 128 / 255, 128 / 255, 1],
                      [0, 128 / 255, 1, 1], [128 / 255, 128 / 255, 128 / 255, 128 / 255]]
            var out = []
            for (var i = 0; i < px.length; ++i) {
                var p = px[i], a = p[3], am = Math.max(a, 1 / 255)
                var m = (Math.abs(2 * p[0] - a) + Math.abs(2 * p[1] - a) + Math.abs(2 * p[2] - a)) / am / 3
                var w = colorWeight * (1 - m) + monochromeWeight * m
                var o = []
                for (var k = 0; k < 3; ++k)
                    o.push(Math.round(Math.min(1, Math.max(0, ((1 - w) * p[k] + w * t[k] * a) * opacity)) * 255))
                out.push(o)
            }
            return out
        }

        function near(actual, wanted, what) {
            for (var i = 0; i < wanted.length; ++i) {
                for (var k = 0; k < 3; ++k) {
                    verify(Math.abs(actual[i][k] - wanted[i][k]) <= 3,
                           what + ": pixel " + i + " channel " + k + " is " + actual[i][k]
                           + ", wanted " + wanted[i][k] + " (" + JSON.stringify(actual) + ")")
                }
            }
        }

        function test_defaults() {
            compare(plain.colorWeight, 0.4)
            compare(plain.monochromeWeight, 1.0)
            verify(Qt.colorEqual(plain.highlightColor, "white"), "highlightColor " + plain.highlightColor)
            verify(Qt.colorEqual(plain.color, "transparent"), "color " + plain.color)
        }

        function test_untinted() {
            // Neither highlighted nor color set: the plain image.
            near(levels(defaultsHolder), [[255, 255, 255], [0, 0, 0], [128, 128, 128], [0, 128, 255],
                                          [128, 128, 128]], "untinted")
        }

        function test_colorTint() {
            image.color = "red"
            // White, black and the alpha-128 white take the full tint (m 1);
            // mid-grey keeps 60 % of itself; (0, 128, 255) has m 2/3.
            near(levels(holder), expected([1, 0, 0, 1], 0.4, 1.0, 1.0), "red tint")
            near(levels(holder), [[255, 0, 0], [255, 0, 0], [179, 77, 77], [204, 25, 51], [128, 0, 0]],
                 "red tint, by hand")
        }

        function test_weights() {
            image.color = "#00ff00"
            image.colorWeight = 1.0
            image.monochromeWeight = 0.0
            near(levels(holder), expected([0, 1, 0, 1], 1.0, 0.0, 1.0), "colorWeight 1, monochromeWeight 0")
            image.colorWeight = 0.0
            near(levels(holder), expected([0, 1, 0, 1], 0.0, 0.0, 1.0), "no weight: the image")
        }

        function test_highlighted() {
            image.highlightColor = "#0000ff"
            image.highlighted = true
            near(levels(holder), expected([0, 0, 1, 1], 0.4, 1.0, 1.0), "highlightColor while highlighted")
            image.color = "red"
            near(levels(holder), expected([0, 0, 1, 1], 0.4, 1.0, 1.0), "highlightColor over color")
            image.highlighted = false
            near(levels(holder), expected([1, 0, 0, 1], 0.4, 1.0, 1.0), "color again")
        }

        function test_reset() {
            image.color = "red"
            near(levels(holder), expected([1, 0, 0, 1], 0.4, 1.0, 1.0), "set")
            image.color = undefined
            verify(!image._keelTinted)
            near(levels(holder), [[255, 255, 255], [0, 0, 0], [128, 128, 128], [0, 128, 255], [128, 128, 128]],
                 "reset: untinted")
            // Assigning transparent still sets it: the tint is drawn. As in
            // Silica the equal value does not repaint (B16 Q3): the tint
            // shows with the next repaint, here a weight change.
            image.color = "transparent"
            verify(image._keelTinted)
            near(levels(holder), [[255, 255, 255], [0, 0, 0], [128, 128, 128], [0, 128, 255], [128, 128, 128]],
                 "equal colour: no repaint yet")
            image.colorWeight = 0.5
            image.colorWeight = 0.4
            near(levels(holder), expected([0, 0, 0, 0], 0.4, 1.0, 1.0), "transparent tint")
        }

        // As in Silica: setting the colour it already has marks it set
        // without a repaint; a new value repaints at once.
        function test_equal_colour_does_not_repaint() {
            image.color = "red"
            near(levels(holder), expected([1, 0, 0, 1], 0.4, 1.0, 1.0), "red")
            image.color = undefined
            near(levels(holder), [[255, 255, 255], [0, 0, 0], [128, 128, 128], [0, 128, 255], [128, 128, 128]],
                 "reset repaints (the value changed)")
            spy.target = image
            spy.signalName = "colorChanged"
            spy.clear()
            image.color = "transparent"
            compare(spy.count, 0, "equal value: no colorChanged")
            verify(image._keelTinted, "but set")
            near(levels(holder), [[255, 255, 255], [0, 0, 0], [128, 128, 128], [0, 128, 255], [128, 128, 128]],
                 "set to its own value: still the untinted frame")
            image.color = "#00ff00"
            compare(spy.count, 1)
            near(levels(holder), expected([0, 1, 0, 1], 0.4, 1.0, 1.0), "a new value repaints")
        }

        function test_opacity() {
            image.color = "red"
            image.opacity = 0.5
            near(levels(holder), expected([1, 0, 0, 1], 0.4, 1.0, 0.5), "opacity 0.5")
        }
    }
}
