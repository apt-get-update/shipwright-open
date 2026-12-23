// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme._wallpaperOverlayColor and Palette._wallpaperOverlayColor, against
// design/silica-spec/6-background-gpu.adoc, B17 Q10 (CORRECTED B18) and
// 3-look.adoc ANSWERED B18: read-only, notify wallpaperOverlayColorChanged;
// no ambience key, always black at alpha 153 for LightOnDark and white at
// alpha 90 for DarkOnLight; the palette's follows its own (written or
// inherited) colour scheme. (The light Theme case runs in tests/ambience,
// with a darkonlight ambience.)
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 100
    height: 100

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    SignalSpy { id: paletteSpy; target: app.palette; signalName: "wallpaperOverlayColorChanged" }

    TestCase {
        name: "WallpaperOverlayColor"
        when: windowShown

        function alpha(c) {
            return Math.round(c.a * 255)
        }

        function test_theme_dark_default() {
            compare(Theme.colorScheme, Theme.LightOnDark)
            var c = Theme._wallpaperOverlayColor
            compare(Math.round(c.r * 255), 0)
            compare(Math.round(c.g * 255), 0)
            compare(Math.round(c.b * 255), 0)
            compare(alpha(c), 153)
            compare(typeof Theme.wallpaperOverlayColorChanged, "function")
        }

        function test_theme_read_only() {
            var before = Theme._wallpaperOverlayColor
            try {
                Theme._wallpaperOverlayColor = "red"
            } catch (e) {
            }
            compare(Theme._wallpaperOverlayColor, before)
        }

        function test_palette_follows_its_scheme() {
            var c = app.palette._wallpaperOverlayColor
            compare(alpha(c), 153)
            compare(Math.round(c.r * 255), 0)
            paletteSpy.clear()
            app.palette.colorScheme = Theme.DarkOnLight
            verify(paletteSpy.count >= 1)
            c = app.palette._wallpaperOverlayColor
            compare(Math.round(c.r * 255), 255)
            compare(Math.round(c.g * 255), 255)
            compare(Math.round(c.b * 255), 255)
            compare(alpha(c), 90)
            app.palette.colorScheme = undefined
            compare(alpha(app.palette._wallpaperOverlayColor), 153)
        }

        // B18: no ambience key, so both palette branches (copy the source,
        // or scheme defaults once colorScheme / highlightColor is written)
        // give the default for the palette's scheme.
        function test_palette_written_and_inherited() {
            // The parent is a SilicaControl: a plain SilicaItem is not a
            // palette source (tst_palettesource.qml).
            var o = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaControl { "
                                       + "palette.colorScheme: Theme.LightOnDark; "
                                       + "SilicaItem { objectName: \"child\" } }", root, "overlayprobe")
            // Written to the ambience's own scheme: still the default.
            compare(alpha(o.palette._wallpaperOverlayColor), 153)
            var child = null
            for (var i = 0; i < o.children.length; ++i) {
                if (o.children[i].objectName === "child")
                    child = o.children[i]
            }
            verify(child)
            compare(alpha(child.palette._wallpaperOverlayColor), 153)
            o.palette.colorScheme = Theme.DarkOnLight
            // The child inherits the scheme, so its value follows.
            compare(alpha(child.palette._wallpaperOverlayColor), 90)
            compare(Math.round(child.palette._wallpaperOverlayColor.r * 255), 255)
            // A written highlight alone keeps the inherited scheme.
            child.palette.highlightColor = "#ff0000"
            compare(alpha(child.palette._wallpaperOverlayColor), 90)
            o.destroy()
        }
    }
}
