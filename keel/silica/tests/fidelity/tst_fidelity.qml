// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
// Look fidelity on an Xperia 10 profile (1080x2520 offscreen screen, 6.0",
// pixelRatio 1.75; tests/CMakeLists.txt): the Theme values, colours, the
// ambience background and the glass glow measured from published Sailfish
// OS screenshots (screenshots/reference/SOURCES.md), so that they cannot
// regress unnoticed.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0 as Private

Item {
    width: 540
    height: 960

    ApplicationWindow {
        id: appWindow
        width: 270
        height: 630
    }

    // A glass item without a size: Silica's TextSwitch and Switch rely on its
    // implicit size (Theme.itemSizeMedium at the current pixelRatio, as an
    // integer).
    Private.GlassItem {
        id: sizeProbe
        visible: false
    }

    // A checked TextSwitch's indicator as Silica sets it up (look spec): no
    // size, radius, ratio or pattern of its own, falloffRadius
    // defaultFalloffRadius, brightness 1, white; the halo is left out here.
    Rectangle {
        id: glassHolder
        x: 300
        width: glass.width
        height: glass.height
        color: "black"
        Private.GlassItem {
            id: glass
            color: "white"
            falloffRadius: defaultFalloffRadius
        }
    }

    TestCase {
        id: test
        name: "Fidelity"
        when: windowShown

        function test_device_metrics() {
            compare(KeelSilica.Screen.width, 1080)
            compare(KeelSilica.Screen.sizeCategory, KeelSilica.Screen.Medium)
            compare(Theme.pixelRatio, 1.75)
            compare(Theme.fontSizeTiny, 36)
            compare(Theme.fontSizeExtraSmall, 42)
            compare(Theme.fontSizeSmall, 50)    // 28 x 1.75 = 49, rounded to even
            compare(Theme.fontSizeMedium, 56)
            compare(Theme.fontSizeLarge, 70)
            compare(Theme.fontSizeExtraLarge, 88)
            // Silica's: 4 x paddingSmall, 4 x evenRound(6 x 1.75) = 40
            // (3-look.adoc, B12 Theme Q5); 42 was Keel's round(24 x 1.75),
            // read indirectly from a screenshot (±1 px), not measured.
            compare(Theme.paddingSmall, 10)
            compare(Theme.paddingMedium, 20)
            compare(Theme.paddingLarge, 40)
            compare(Theme.horizontalPageMargin, 48)
            compare(Theme.itemSizeExtraSmall, 123)
            compare(Theme.itemSizeSmall, 140)
            compare(Theme.buttonWidthSmall, 472)    // (1080 - 2 x 48 - 40) / 2
            compare(Theme.buttonWidthExtraSmall, 301)    // (1080 - 2 x 48 - 80) / 3
            // Phone covers (B12 Theme Q3): side room 2 x trunc(10 + 40) =
            // 100; (1080 - 100 - 40) / 2 = 470 and (1080 - 100 - 80) / 3 =
            // 300 wide, at 237/148 high, even.
            compare(Theme.coverSizeLarge, Qt.size(470, 752))
            compare(Theme.coverSizeSmall, Qt.size(300, 480))
            compare(Theme.fontFamily, "Sail Sans Pro Light")
            compare(Theme.fontFamilyHeading, "Sail Sans Pro Light")
        }

        function near(a, b, tolerance) {
            var x = Qt.lighter(a, 1.0), y = Qt.lighter(b, 1.0)
            return Math.abs(x.r - y.r) * 255 <= tolerance && Math.abs(x.g - y.g) * 255 <= tolerance
                    && Math.abs(x.b - y.b) * 255 <= tolerance
        }

        function test_ambience_colours() {
            verify(Qt.colorEqual(Theme.secondaryColor, "#bababa"))
            // Sailfish's water ambience: secondary highlight #62b9c4, and the
            // menu background of a fully saturated #7ff0fe.
            verify(near(Theme.secondaryHighlightFromColor("#7ff0fe", Theme.LightOnDark), "#62b9c4", 3))
            var hb = Qt.lighter(Theme.highlightBackgroundFromColor("#7ff0fe", Theme.LightOnDark), 1.0)
            verify(hb.r < 0.05 && hb.hsvSaturation > 0.95, "saturated: " + hb)
        }


        function findNamed(item, name) {
            if (!item)
                return null
            if (item.objectName === name)
                return item
            for (var i = 0; i < item.children.length; ++i) {
                var found = findNamed(item.children[i], name)
                if (found)
                    return found
            }
            return null
        }

        function test_window_draws_the_ambience() {
            var win = appWindow
            var wallpaper = findNamed(win, "keelAmbienceWallpaper")
            verify(wallpaper, "the window draws the ambience wallpaper")
            tryCompare(wallpaper, "status", Image.Ready, 5000)
            compare(wallpaper.source.toString().indexOf("image://keelambience/"), 0)
            waitForRendering(win)
            var image = grabImage(win)
            // Not a flat colour: the blurred wallpaper plus the dither.
            var colours = {}
            for (var y = 0; y < 630; y += 7)
                for (var x = 0; x < 270; x += 5)
                    colours[image.red(x, y) + "," + image.green(x, y) + "," + image.blue(x, y)] = true
            verify(Object.keys(colours).length > 40, Object.keys(colours).length + " colours")
            // Dark, as Sailfish dims the wallpaper behind apps.
            var l = (image.red(135, 315) + image.green(135, 315) + image.blue(135, 315)) / 3 / 255
            verify(l < 0.35, "lightness " + l)
        }


        // Mean brightness on a ring of radius r around the centre (the dither
        // makes single pixels meaningless).
        function ring(image, r) {
            var sum = 0, n = 0
            for (var a = 0; a < 360; a += 3) {
                var x = Math.round(glass.width / 2 - 0.5 + r * Math.cos(a * Math.PI / 180))
                var y = Math.round(glass.height / 2 - 0.5 + r * Math.sin(a * Math.PI / 180))
                sum += image.red(x, y) / 255
                ++n
            }
            return sum / n
        }

        function test_glass_default_size() {
            compare(sizeProbe.implicitWidth, Math.floor(Theme.itemSizeMedium))
            compare(sizeProbe.implicitHeight, Math.floor(Theme.itemSizeMedium))
            compare(sizeProbe.implicitWidth, 175)
        }

        function test_glass_glow_profile() {
            var item = glassHolder
            waitForRendering(item)
            var image = grabImage(item)
            // Measured on a checked TextSwitch (in screenshot pixels; its glass
            // item is 175 px): full at the centre, about half at 16 px, a tenth
            // at 36.9 px, nothing at 60 px. The look spec's shader with the
            // theme pattern predicts 1.0 / 0.61 / 0.125 / 0.011.
            verify(ring(image, 0) > 0.9, "centre " + ring(image, 0))
            var half = ring(image, 0.13 * 123)
            verify(half > 0.3 && half < 0.75, "at 16 px: " + half)
            var tenth = ring(image, 0.30 * 123)
            verify(tenth > 0.04 && tenth < 0.22, "at 36.9 px: " + tenth)
            verify(ring(image, 60) < 0.03, "edge " + ring(image, 60))
        }
    }
}
