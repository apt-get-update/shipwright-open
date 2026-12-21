// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassItem (plugin/cpp/private/glassitem.cpp): its properties and its glow,
// read back from the rendered scene and compared with the single-pass glass
// shader the Silica look spec describes (a flat core of centersize, a disc
// fading over `border`, a Gaussian shine of width `sigma`, the halo in
// backgroundColor, brightness and the pattern raising the colour's weight,
// soft dashes along the item's x axis). glass() below is that rule with the
// spec's property -> uniform mapping (border = radius, sigma = falloffRadius,
// dimmed x 0.3, size 8, centersize from ratio == 0, straight colours, dashes
// and pattern in window pixels).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0  // the glass shaders are in its resources
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 400
    height: 400

    // No pattern term (alpha 0 everywhere), for the profile tests.
    readonly property url clearPattern: Qt.resolvedUrl("data/glass-clear.png")

    Rectangle {
        id: themedHolder
        x: 100
        y: 200
        width: 160
        height: 160
        color: "black"
        Private.GlassItem {
            id: themed
            anchors.fill: parent
            color: "white"
            brightness: 0
        }
    }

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
            pattern: root.clearPattern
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
            pattern: root.clearPattern
        }
    }

    Rectangle {
        id: tallHolder
        x: 320
        width: 40
        height: 200
        color: "black"
        Private.GlassItem {
            id: tall
            anchors.fill: parent
            color: "white"
            radius: 0.1
            falloffRadius: 0.1
            ratio: 0.0
            pattern: root.clearPattern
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
            dot.pattern = root.clearPattern
            bar.dashed = false
            bar.ratio = 0
        }

        function smoothstep(e0, e1, x) {
            var t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }

        // The spec's fragment rule for a pixel centre (px, py) of an item of
        // w x h whose left edge is at window x ox, the spec's mapping.
        // Returns the foreground weight, the halo factor and the dash opacity.
        function glass(item, px, py, ox, pattern) {
            var w = item.width, h = item.height
            var cx = 0, cy = 0
            if (item.ratio === 0) {
                var c = (Math.max(w, h) - Math.min(w, h)) / Math.max(w, h) * 0.5
                if (w >= h)
                    cx = c
                else
                    cy = c
            }
            var dx = Math.max(0, Math.abs(px / w - 0.5) - cx) / (1 - 2 * cx)
            var dy = Math.max(0, Math.abs(py / h - 0.5) - cy) / (1 - 2 * cy)
            var d = Math.sqrt(dx * dx + dy * dy)
            var border = item.radius
            var sigma = item.falloffRadius
            var half = 4  // size is a constant 8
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
            var brightness = item.brightness * (item.dimmed ? 0.3 : 1)
            var weight = dash * Math.min(1, brightness * shine * (1 + shine + 2 * disc) * 0.25
                                         + shine * (pattern || 0))
            return { weight: weight, halo: shine * (1 - disc), dash: dash }
        }

        function near(actual, expected, tolerance, what) {
            verify(Math.abs(actual - expected) <= tolerance,
                   what + ": " + actual.toFixed(3) + ", spec " + expected.toFixed(3))
        }

        function test_api() {
            // The spec's 14 properties and native defaults.
            var names = ["color", "backgroundColor", "pattern", "dimmed", "cache", "radius",
                         "falloffRadius", "defaultFalloffRadius", "ratio", "dashed",
                         "dashOffset", "dashLength", "dashMargin", "brightness"]
            for (var i = 0; i < names.length; ++i)
                verify(probe[names[i]] !== undefined, names[i])
            compare(probe.color, Qt.rgba(1, 1, 1, 1))
            compare(probe.backgroundColor, Qt.rgba(0, 0, 0, 0))
            compare(probe.radius, 0.15)
            compare(probe.falloffRadius, 0.15)
            compare(probe.defaultFalloffRadius, 0.15)
            compare(probe.ratio, 1.0)
            compare(probe.dashLength, 35)
            compare(probe.dashMargin, 15)
            compare(probe.dashOffset, 0)
            compare(probe.brightness, 1.0)
            compare(probe.dimmed, false)
            compare(probe.dashed, false)
            compare(probe.cache, true)
            // radius and falloffRadius reset to 0.15.
            probe.radius = 0.3
            probe.radius = undefined
            compare(probe.radius, 0.15)
            probe.falloffRadius = 0.3
            probe.falloffRadius = undefined
            compare(probe.falloffRadius, 0.15)
        }

        // pattern: a URL, by default the theme's glass pattern (Keel: its own
        // 16 x 16 tile, mean alpha 0.166 as Silica's), followed until
        // written; reset follows the theme again.
        function test_pattern_default() {
            var theme = "qrc:/qt/qml/Sailfish/Silica/ambience/glass-pattern.png"
            compare(probe.pattern.toString(), theme)
            probe.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            compare(patternSpy.count, 1)
            probe.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            compare(patternSpy.count, 1)
            probe.pattern = undefined
            compare(probe.pattern.toString(), theme)
            compare(patternSpy.count, 2)
        }

        // Implicit size: Theme.itemSizeMedium, as an integer.
        function test_implicit_size() {
            compare(probe.implicitWidth, Math.floor(Theme.itemSizeMedium))
            compare(probe.implicitHeight, Math.floor(Theme.itemSizeMedium))
        }

        // The theme pattern's statistics (Silica's: 16 x 16, white, half the
        // texels clear, specks up to 0.96, mean alpha 0.166), read back through
        // the pattern term: brightness 0 leaves weight = shine x alpha.
        function test_theme_pattern_term() {
            waitForRendering(themedHolder)
            var image = grabImage(themedHolder)
            var sum = 0, max = 0, clear = 0
            for (var y = 72; y < 88; ++y) {
                for (var x = 72; x < 88; ++x) {
                    var g = glass(themed, x + 0.5, y + 0.5, 100, 1)
                    var alpha = image.red(x, y) / 255 / g.weight
                    sum += alpha
                    max = Math.max(max, alpha)
                    if (image.red(x, y) === 0)
                        ++clear
                }
            }
            near(sum / 256, 0.166, 0.01, "mean alpha")
            verify(max > 0.9, "brightest speck " + max)
            compare(clear, 128)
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

        // Colour, opacity and brightness scale the weight; dimmed x 0.3.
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
            near(g.weight, 0.3, 0.005, "spec weight when dimmed")
            near(image.red(50, 50) / 255, g.weight, 0.03, "dimmed centre")
        }

        // Colour uniforms are straight RGBA: a half-transparent red mixes to
        // (w, 0, 0, w / 2), so over black the red is the full weight.
        function test_straight_colour() {
            dot.color = Qt.rgba(1, 0, 0, 0.5)
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            for (var x = 50; x < 90; x += 5) {
                var g = glass(dot, x + 0.5, 50.5, 0)
                near(image.red(x, 50) / 255, g.weight, 0.03, "straight red x=" + x)
            }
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
        }

        // ratio 0: a flat core along the long axis.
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

        // A tall item with ratio 0: the core runs along y.
        function test_tall_capsule() {
            waitForRendering(tallHolder)
            var image = grabImage(tallHolder)
            for (var y = 0; y < 200; y += 7) {
                var g = glass(tall, 20.5, y + 0.5, 320)
                near(image.red(20, y) / 255, g.weight, 0.03, "tall y=" + y)
            }
            near(image.red(20, 100) / 255, image.red(20, 40) / 255, 0.01, "flat core along y")
        }

        // Only ratio == 0 vs != 0 matters: 0.5 is a dot as 1 is.
        function test_ratio_zero_or_not() {
            bar.ratio = 0.5
            waitForRendering(barHolder)
            var image = grabImage(barHolder)
            for (var x = 0; x < 300; x += 15) {
                var g = glass(bar, x + 0.5, 30.5, 0)
                near(image.red(x, 30) / 255, g.weight, 0.03, "ratio 0.5 x=" + x)
            }
            verify(image.red(60, 30) < image.red(150, 30) - 20, "no flat core")
        }

        // Dashes along x in window pixels: dashLength lit, every dashLength +
        // dashMargin, shifted by dashOffset, with ends soft over 4 px.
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
            verify(lit > 60 && dark > 80, "lit " + lit + ", dark " + dark)
        }

        // The pattern's alpha adds shine x alpha to the weight; 1 texel per
        // window pixel, from the window's centre (here every other column).
        function test_pattern() {
            dot.brightness = 0.3
            dot.pattern = Qt.resolvedUrl("data/glass-pattern.png")
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            for (var x = 60; x < 96; x += 1) {
                // Window x - width/2 (200) keeps the parity of x.
                var g = glass(dot, x + 0.5, 50.5, 0, x % 2 === 0 ? 1 : 0)
                near(image.red(x, 50) / 255, g.weight, 0.03, "pattern x=" + x)
            }
            verify(image.red(70, 50) - image.red(71, 50) > 40, "opaque column brighter")
        }

        // No pattern texture (an unloadable URL): the pattern term is 1.
        function test_missing_pattern() {
            dot.brightness = 0.3
            ignoreWarning(new RegExp("GlassItem: cannot load the pattern"))
            dot.pattern = Qt.resolvedUrl("data/no-such-pattern.png")
            waitForRendering(dotHolder)
            var image = grabImage(dotHolder)
            for (var x = 60; x < 96; x += 4) {
                var g = glass(dot, x + 0.5, 50.5, 0, 1)
                near(image.red(x, 50) / 255, g.weight, 0.03, "no texture x=" + x)
            }
        }
    }
}
