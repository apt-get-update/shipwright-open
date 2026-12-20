// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassItem (plugin/cpp/private/glassitem.cpp): its properties and its glow,
// read back from the rendered scene and compared with the single-pass glass
// shader the Silica look spec describes (a flat core of centersize, a disc
// fading over `border`, a Gaussian shine of width `sigma`, the halo in
// backgroundColor, brightness and the pattern raising the colour's weight,
// soft dashes along the item's x axis). glassWeight() below is that rule, with
// Keel's mapping of the properties onto it (glassitem.h).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0  // the glass shaders are in its resources
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 400
    height: 300

    Rectangle {
        id: dotHolder
        width: 100
        height: 100
        color: "black"
        Private.GlassItem {
            id: dot
            anchors.fill: parent
            color: "white"
            radius: 0.22
            falloffRadius: 0.17
        }
    }

    Rectangle {
        id: barHolder
        y: 120
        width: 300
        height: 60
        color: "black"
        Private.GlassItem {
            id: bar
            anchors.fill: parent
            color: "white"
            radius: 0.1
            falloffRadius: 0.1
            ratio: 0.0
        }
    }

    Private.GlassItem {
        id: probe
        visible: false
    }

    SignalSpy { id: patternSpy; target: probe; signalName: "patternChanged" }

    TestCase {
        name: "GlassItem"
        when: windowShown

        function init() {
            dot.color = "white"
            dot.backgroundColor = "transparent"
            dot.opacity = 1
            dot.brightness = 1
            dot.dimmed = false
            dot.pattern = ""
            bar.dashed = false
        }

        function smoothstep(e0, e1, x) {
            var t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }

        // The spec's fragment rule for a pixel centre (px, py) of an item of
        // w x h at the window's (ox, oy), Keel's property mapping. Returns
        // the foreground weight, the halo factor and the dash opacity.
        function glass(item, px, py, ox, pattern) {
            var w = item.width, h = item.height
            var cx = (1 - item.ratio) * Math.max(0, 0.5 - h / (2 * w))
            var dx = Math.max(0, Math.abs(px / w - 0.5) - cx) / (1 - 2 * cx)
            var dy = Math.abs(py / h - 0.5)
            var d = Math.sqrt(dx * dx + dy * dy)
            var border = item.radius
            var sigma = Math.SQRT2 * item.falloffRadius
            var size = Math.max(1, 2 * item.radius * h)
            var half = size / 2
            var dash = 1
            if (item.dashed && item.dashLength > half) {
                var period = item.dashLength + item.dashMargin
                var t = (ox + px - item.dashOffset) % period
                if (t < 0)
                    t += period
                dash = smoothstep(0, half, t) * (1 - smoothstep(item.dashLength - half, item.dashLength, t))
            }
            var disc = 1 - smoothstep(0, 1, d / border)
            var shine = dash * Math.min(1, Math.pow(2, -d * d / (sigma * sigma)))
            var brightness = item.brightness * (item.dimmed ? 0.5 : 1)
            var weight = dash * Math.min(1, brightness * shine * (1 + shine + 2 * disc) * 0.25
                                         + shine * (pattern || 0))
            return { weight: weight, halo: shine * (1 - disc), dash: dash }
        }

        function near(actual, expected, tolerance, what) {
            verify(Math.abs(actual - expected) <= tolerance,
                   what + ": " + actual.toFixed(3) + ", spec " + expected.toFixed(3))
        }

        function test_api() {
            // The spec's 14 properties, with Keel's defaults.
            var names = ["color", "backgroundColor", "pattern", "dimmed", "cache", "radius",
                         "falloffRadius", "defaultFalloffRadius", "ratio", "dashed",
                         "dashOffset", "dashLength", "dashMargin", "brightness"]
            for (var i = 0; i < names.length; ++i)
                verify(probe[names[i]] !== undefined, names[i])
            compare(probe.defaultFalloffRadius, 0.17)
            compare(probe.brightness, 1.0)
            compare(probe.ratio, 1.0)
            compare(probe.dimmed, false)
            compare(probe.dashed, false)
            compare(probe.cache, true)
            compare(probe.pattern.toString(), "")
            probe.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            compare(patternSpy.count, 1)
            probe.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            compare(patternSpy.count, 1)
            probe.pattern = ""
            compare(patternSpy.count, 2)
        }

        // A dot: the Gaussian/disc profile out from the centre, in white on
        // black, so the red channel is the foreground weight.
        function test_dot_profile() {
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            var y = 50
            for (var x = 50; x < 100; x += 3) {
                var g = glass(dot, x + 0.5, y + 0.5, 0)
                near(image.red(x, y) / 255, g.weight, 0.03, "dot x=" + x)
            }
            // Vertically too (a round dot, not a bar).
            for (y = 50; y < 100; y += 7) {
                g = glass(dot, 50.5, y + 0.5, 0)
                near(image.green(50, y) / 255, g.weight, 0.03, "dot y=" + y)
            }
        }

        // Colour, opacity and brightness scale the weight; dimmed halves it.
        function test_colour_opacity_brightness() {
            dot.color = "#ff0000"
            dot.opacity = 0.5
            dot.brightness = 0.6
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            var g = glass(dot, 50.5, 50.5, 0)
            near(image.red(50, 50) / 255, 0.5 * g.weight, 0.03, "red at the centre")
            near(image.green(50, 50) / 255, 0, 0.01, "green at the centre")
            g = glass(dot, 70.5, 50.5, 0)
            near(image.red(70, 50) / 255, 0.5 * g.weight, 0.03, "red at 0.2 h")
            dot.opacity = 1
            dot.brightness = 1
            dot.dimmed = true
            waitForRendering(dotHolder)
            image = grabImage(dotHolder)
            g = glass(dot, 50.5, 50.5, 0)
            near(g.weight, 0.5, 0.005, "spec weight when dimmed")
            near(image.red(50, 50) / 255, g.weight, 0.03, "dimmed centre")
            dot.dimmed = false
            dot.color = "white"
        }

        // The halo: backgroundColor x shine x (1 - disc), under the colour.
        function test_background_halo() {
            dot.color = "transparent"
            dot.backgroundColor = "#00ff00"
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            near(image.green(50, 50) / 255, 0, 0.02, "no halo in the disc")
            for (var x = 75; x < 100; x += 4) {
                var g = glass(dot, x + 0.5, 50.5, 0)
                near(image.green(x, 50) / 255, g.halo * (1 - g.weight), 0.03, "halo x=" + x)
            }
            dot.backgroundColor = "transparent"
            dot.color = "white"
        }

        // ratio 0: a flat core along the width, ends that fall off as the dot's.
        function test_capsule() {
            waitForRendering(barHolder)
            var image = grabImage(barHolder)
            for (var x = 0; x < 300; x += 9) {
                var g = glass(bar, x + 0.5, 30.5, 0)
                near(image.red(x, 30) / 255, g.weight, 0.03, "bar x=" + x)
            }
            near(image.red(150, 30) / 255, image.red(60, 30) / 255, 0.01, "flat core")
            for (var y = 30; y < 60; y += 4) {
                g = glass(bar, 150.5, y + 0.5, 0)
                near(image.red(150, y) / 255, g.weight, 0.03, "bar y=" + y)
            }
        }

        // Dashes along x: dashLength lit, every dashLength + dashMargin,
        // shifted by dashOffset, with soft ends of half `size`.
        function test_dashes() {
            bar.dashLength = 20
            bar.dashMargin = 20
            bar.dashOffset = 5
            bar.dashed = true
            waitForRendering(barHolder)
            var image = grabImage(barHolder)
            var lit = 0, dark = 0
            for (var x = 30; x < 270; x += 1) {
                var g = glass(bar, x + 0.5, 30.5, 0)
                near(image.red(x, 30) / 255, g.weight, 0.04, "dashed x=" + x)
                if (g.dash > 0.99) ++lit
                if (g.dash < 0.01) ++dark
            }
            verify(lit > 40 && dark > 80, "lit " + lit + ", dark " + dark)
            bar.dashed = false
        }

        // The pattern's alpha adds shine x alpha to the weight; tiled over the
        // scene at device pixels (here every other column opaque).
        function test_pattern() {
            dot.brightness = 0.3
            dot.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            for (var x = 60; x < 96; x += 1) {
                var g = glass(dot, x + 0.5, 50.5, 0, x % 2 === 0 ? 1 : 0)
                near(image.red(x, 50) / 255, g.weight, 0.03, "pattern x=" + x)
            }
            verify(image.red(80, 50) - image.red(81, 50) > 40, "opaque column brighter")
        }
    }
}
