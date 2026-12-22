// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// OverlayGradientBase (plugin/cpp/private/overlaygradient.cpp), against the
// background spec (design/silica-spec/6-background-gpu.adoc, section 5): its
// properties and defaults, the corner colours per direction, the noise's
// red channel x noiseWeight taken off the alpha only (never below 0), the
// noise sampled nearest, one texel per window pixel, fixed to the window.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0  // the gradient's shaders are in its resources
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 400
    height: 300

    // 1 x 1, red 255: the full noiseWeight off every pixel.
    readonly property url fullNoise: Qt.resolvedUrl("data/noise-full.png")
    // 2 x 2 checkerboard of red 255 and red 0.
    readonly property url checkerNoise: Qt.resolvedUrl("data/noise-checker.png")

    Rectangle {
        id: holder
        width: 100
        height: 100
        color: "black"
        Private.OverlayGradientBase {
            id: gradient
            anchors.fill: parent
            startColor: "white"
            endColor: Qt.rgba(1, 1, 1, 0)
            noiseWeight: 0
        }
    }

    Rectangle {
        id: flatHolder
        y: 120
        width: 100
        height: 40
        color: "black"
        Private.OverlayGradientBase {
            id: flat
            x: 0
            width: 60
            height: 40
            startColor: Qt.rgba(1, 1, 1, 0.5)
            endColor: Qt.rgba(1, 1, 1, 0.5)
        }
    }

    // Opacity < 1: the spec's a = max(0, o·A − n·w), output (rgb·o·a, a).
    Rectangle {
        id: fadeHolder
        y: 180
        width: 100
        height: 40
        color: "black"
        Item {
            id: fadeParent
            anchors.fill: parent
            Private.OverlayGradientBase {
                id: fade
                width: 60
                height: 40
                startColor: "white"
                endColor: "white"
                noiseWeight: 0
            }
        }
    }

    TestCase {
        name: "OverlayGradient"
        when: windowShown

        function level(image, x, y) {
            return Math.round(image.pixel(x, y).r * 255)
        }

        function near(actual, expected, tolerance, what) {
            verify(Math.abs(actual - expected) <= tolerance,
                   what + ": " + actual + ", expected " + expected)
        }

        function init() {
            gradient.direction = Private.OverlayGradientBase.TopToBottom
            gradient.opacity = 1
            flat.noise = ""
            flat.noiseWeight = 0.1
            flat.startColor = Qt.rgba(1, 1, 1, 0.5)
            flat.endColor = Qt.rgba(1, 1, 1, 0.5)
            flat.x = 0
        }

        function test_api() {
            var g = createTemporaryQmlObject("import Sailfish.Silica.private 1.0; OverlayGradientBase {}", root)
            compare(g.noiseWeight, 0.1)
            compare(g.direction, Private.OverlayGradientBase.TopToBottom)
            compare(g.noise.toString(), "")
            compare(Private.OverlayGradientBase.LeftToRight, 0)
            compare(Private.OverlayGradientBase.RightToLeft, 1)
            compare(Private.OverlayGradientBase.TopToBottom, 2)
            compare(Private.OverlayGradientBase.BottomToTop, 3)
            verify(g.palette.overlayBackgroundColor !== undefined)
            // Both colours start as opaque black, not invalid (spec 5, ANSWERED Q2).
            verify(Qt.colorEqual(g.startColor, Qt.rgba(0, 0, 0, 1)), "startColor " + g.startColor)
            verify(Qt.colorEqual(g.endColor, Qt.rgba(0, 0, 0, 1)), "endColor " + g.endColor)
        }

        // The item's (inherited) opacity counts twice in the colour: white at
        // o = 0.5 is a = 0.5, rgb 1 x 0.5 x 0.5 = 0.25 over black (64), not
        // the plainly premultiplied 0.5 (128). Spec 5, ANSWERED Q1.
        function test_opacityTwiceInColour() {
            fade.opacity = 1
            fadeParent.opacity = 1
            near(level(grabImage(fadeHolder), 30, 20), 255, 1, "opacity 1")
            fade.opacity = 0.5
            near(level(grabImage(fadeHolder), 30, 20), 64, 2, "own opacity 0.5")
            fade.opacity = 1
            fadeParent.opacity = 0.5
            near(level(grabImage(fadeHolder), 30, 20), 64, 2, "inherited opacity 0.5")
            fade.opacity = 0.5
            // o = 0.25: a = 0.25, rgb 0.25 x 0.25 = 0.0625 (16).
            near(level(grabImage(fadeHolder), 30, 20), 16, 2, "opacity 0.25")
            fade.opacity = 1
            fadeParent.opacity = 1
            near(level(grabImage(fadeHolder), 30, 20), 255, 1, "back to opacity 1")
        }

        function test_opacityWithNoise() {
            // a = max(0, o·A − n·w) = 0.5 - 0.2 = 0.3; rgb 1 x 0.5 x 0.3 = 0.15 (38).
            fade.noise = root.fullNoise
            fade.noiseWeight = 0.2
            fade.opacity = 0.5
            near(level(grabImage(fadeHolder), 30, 20), 38, 2, "opacity and noise")
            fade.opacity = 1
            fade.noiseWeight = 0
            fade.noise = ""
        }

        function test_overlayGradientNoise() {
            // Silica's OverlayGradient.qml names "noise.png" next to itself:
            // Keel ships its own tile there (a load failure warns, and a
            // warning fails the test).
            var g = createTemporaryQmlObject("import Sailfish.Silica.private 1.0; OverlayGradient { width: 10; height: 10 }", root)
            compare(g.noise.toString(), "qrc:/qt/qml/Sailfish/Silica/private/noise.png")
            compare(g.noiseWeight, 0.1)
            compare(g.direction, Private.OverlayGradientBase.TopToBottom)
            waitForRendering(g)
        }

        // Pixel centres at 0.5 and 99.5 of 100: the start edge 0.995, the end 0.005.
        function checkDirection(direction, startX, startY, endX, endY) {
            gradient.direction = direction
            var image = grabImage(holder)
            near(level(image, startX, startY), 254, 2, "start edge, direction " + direction)
            near(level(image, endX, endY), 1, 2, "end edge, direction " + direction)
            near(level(image, 50, 50), 126, 3, "middle, direction " + direction)
        }

        function test_directions() {
            checkDirection(Private.OverlayGradientBase.TopToBottom, 50, 0, 50, 99)
            checkDirection(Private.OverlayGradientBase.BottomToTop, 50, 99, 50, 0)
            checkDirection(Private.OverlayGradientBase.LeftToRight, 0, 50, 99, 50)
            checkDirection(Private.OverlayGradientBase.RightToLeft, 99, 50, 0, 50)
        }

        function test_directionAxis() {
            // A vertical gradient is flat along x, a horizontal one along y.
            gradient.direction = Private.OverlayGradientBase.TopToBottom
            var image = grabImage(holder)
            near(level(image, 2, 30), level(image, 97, 30), 1, "TopToBottom along x")
            gradient.direction = Private.OverlayGradientBase.LeftToRight
            image = grabImage(holder)
            near(level(image, 30, 2), level(image, 30, 97), 1, "LeftToRight along y")
        }

        function test_noiseTakesAlpha() {
            var image = grabImage(flatHolder)
            near(level(image, 30, 20), 128, 2, "no noise texture: no dither")
            flat.noise = root.fullNoise
            flat.noiseWeight = 0.2
            image = grabImage(flatHolder)
            // alpha 0.5 - 1 x 0.2 = 0.3, white premultiplied over black.
            near(level(image, 30, 20), 77, 2, "alpha less noise x weight")
            flat.noiseWeight = 0
            image = grabImage(flatHolder)
            near(level(image, 30, 20), 128, 2, "noiseWeight 0")
            // Never below zero.
            flat.startColor = Qt.rgba(1, 1, 1, 0.05)
            flat.endColor = Qt.rgba(1, 1, 1, 0.05)
            flat.noiseWeight = 0.2
            image = grabImage(flatHolder)
            near(level(image, 30, 20), 0, 1, "clamped at 0")
        }

        function test_noiseOnlyRemoves() {
            // Red noise never adds colour or alpha: a texel of red 0 leaves
            // the colour as it is, one of red 255 only dims it.
            flat.noise = root.checkerNoise
            flat.noiseWeight = 0.2
            var image = grabImage(flatHolder)
            for (var x = 10; x < 14; ++x) {
                var v = level(image, x, 20)
                verify(Math.abs(v - 128) <= 2 || Math.abs(v - 77) <= 2, "x " + x + ": " + v)
            }
        }

        function test_noiseNearestOnePixelPerTexel() {
            flat.noise = root.checkerNoise
            flat.noiseWeight = 0.2
            var image = grabImage(flatHolder)
            var a = level(image, 20, 20)
            var b = level(image, 21, 20)
            verify(Math.abs(a - b) >= 45, "neighbours along x differ: " + a + ", " + b)
            near(level(image, 22, 20), a, 2, "period 2 along x")
            near(level(image, 20, 21), b, 2, "checker along y")
            near(level(image, 20, 22), a, 2, "period 2 along y")
        }

        function test_noiseFixedToWindow() {
            flat.noise = root.checkerNoise
            flat.noiseWeight = 0.2
            var before = grabImage(flatHolder)
            var a = level(before, 20, 20)
            var b = level(before, 21, 20)
            flat.x = 1
            var after = grabImage(flatHolder)
            // The same window pixels show the same texels after the move.
            near(level(after, 20, 20), a, 2, "window pixel 20")
            near(level(after, 21, 20), b, 2, "window pixel 21")
        }
    }
}
