// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
// Keel.Ambience reads keel-shell's forwarded dconf keys and KEEL_THEME_
// overrides (environment set by tests/CMakeLists.txt), and applies runtime
// updates in keel-shell's AmbienceChanged format.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Keel 1.0

TestCase {
    name: "AmbienceEnv"

    function test_forwarded_environment() {
        compare(Theme.colorScheme, Theme.DarkOnLight)
        verify(Qt.colorEqual(Theme.primaryColor, "black"))
        // Opaque, as in Sailfish's light ambience files.
        verify(Qt.colorEqual(Theme.secondaryColor, "#454545"))
        compare(Theme.pixelRatio, 2.0)
        compare(Theme.paddingLarge, 48)
        compare(Ambience.source, "defaults + keel-shell environment + KEEL_THEME_ overrides")
    }

    function test_override() {
        verify(Qt.colorEqual(Theme.errorColor, "#ff00ff"))
    }

    function test_highlight_adjusted_for_scheme() {
        // The ambience's own highlight is used as it is.
        verify(Qt.colorEqual(Theme.highlightColor, "#0055aa"))
        // Silica's secondaryHighlightFromColor on a light ambience: 58 +
        // the highlight x 197/255 per channel (3-look.adoc, B12 Theme Q4;
        // airy's #003d76 is its file's own value, not the derivation).
        verify(Qt.colorEqual(Theme.secondaryHighlightColor, "#3a7bbd"))
    }

    // Theme._wallpaperOverlayColor by scheme (6-background-gpu.adoc, B17
    // Q10): white at alpha 90 on this light ambience, black at alpha 153
    // after a switch to dark, re-notified.
    function test_wallpaper_overlay_color() {
        verify(Qt.colorEqual(Theme._wallpaperOverlayColor, Qt.rgba(1, 1, 1, 90 / 255)))
        var spy = Qt.createQmlObject("import QtTest 1.0; SignalSpy { signalName: 'wallpaperOverlayColorChanged' }", this)
        spy.target = Theme
        Ambience.applyForwarded("/desktop/jolla/theme/color_scheme=lightondark\n")
        verify(spy.count > 0)
        verify(Qt.colorEqual(Theme._wallpaperOverlayColor, Qt.rgba(0, 0, 0, 153 / 255)))
        Ambience.applyForwarded("")
        verify(Qt.colorEqual(Theme._wallpaperOverlayColor, Qt.rgba(1, 1, 1, 90 / 255)))
    }

    function test_runtime_update() {
        var spy = Qt.createQmlObject("import QtTest 1.0; SignalSpy { signalName: 'ambienceChanged' }", this)
        spy.target = Ambience
        Ambience.applyForwarded("/desktop/jolla/theme/color/highlight=#ff8800\n/desktop/jolla/theme/color_scheme=lightondark\n")
        compare(spy.count, 1)
        compare(Theme.colorScheme, Theme.LightOnDark)
        verify(Qt.colorEqual(Theme.highlightColor, "#ff8800"))
        verify(Qt.colorEqual(Theme.primaryColor, "white"))
        // Overrides still win.
        verify(Qt.colorEqual(Theme.errorColor, "#ff00ff"))
        compare(Ambience.source, "defaults + keel-shell environment + keel-shell D-Bus + KEEL_THEME_ overrides")
        Ambience.applyForwarded("")
        compare(Theme.colorScheme, Theme.DarkOnLight)
    }

    // Silica's DarkOnLight defaults (3-look.adoc B18): overlay background
    // opaque #eeeeee, background glow the highlight itself (opaque), cover
    // overlay HSV(highlight hue, 0.5, 1.0) at alpha 0.3; the ambience key
    // color/backgroundGlow wins over the default.
    function test_dark_on_light_defaults() {
        var o = Theme.overlayBackgroundColor
        compare([o.r, o.g, o.b, o.a], [0xee / 255, 0xee / 255, 0xee / 255, 1])
        verify(Qt.colorEqual(Theme.backgroundGlowColor, "#ff0055aa"), "glow " + Theme.backgroundGlowColor)
        var c = Theme._coverOverlayColor
        var want = Qt.hsva(Qt.lighter("#0055aa", 1.0).hsvHue, 0.5, 1.0, 0.3)
        verify(Math.abs(c.r - want.r) <= 1.5 / 255 && Math.abs(c.g - want.g) <= 1.5 / 255
               && Math.abs(c.b - want.b) <= 1.5 / 255 && Math.abs(c.a - 0.3) <= 1.5 / 255,
               "cover overlay " + [c.r, c.g, c.b, c.a] + " vs " + [want.r, want.g, want.b, 0.3])
        verify(Qt.colorEqual(Ambience.backgroundGlowColor, "#ff0055aa"))
        Ambience.applyForwarded("/desktop/jolla/theme/color/backgroundGlow=#40ff0000\n")
        verify(Qt.colorEqual(Theme.backgroundGlowColor, "#40ff0000"), "key " + Theme.backgroundGlowColor)
        var p = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaItem {}", this)
        verify(Qt.colorEqual(p.palette.backgroundGlowColor, "#40ff0000"), "palette " + p.palette.backgroundGlowColor)
        p.destroy()
        Ambience.applyForwarded("")
        verify(Qt.colorEqual(Theme.backgroundGlowColor, "#ff0055aa"))
    }

    // Settings > Display > Text size (dconf font/sizeCategory) scales
    // Theme.fontSize* as Silica does; the Base sizes stay. Pixel ratio 2 here.
    function test_text_size() {
        compare(Theme.fontSizeMediumBase, 64)
        compare(Theme.fontSizeMedium, 64)
        var spy = Qt.createQmlObject("import QtTest 1.0; SignalSpy { signalName: 'fontSizeMediumChanged' }", this)
        spy.target = Theme
        Ambience.applyForwarded("/desktop/jolla/theme/font/sizeCategory='huge'\n")
        verify(spy.count > 0)
        compare(Ambience.fontSizeCategory, 2)
        compare(Theme.fontSizeMedium, 80)    // 64 x 1.25
        compare(Theme.fontSizeTiny, 50)      // 40 x 1.25
        compare(Theme.fontSizeHuge, 139)     // 128 x 1.08575
        compare(Theme.fontSizeMediumBase, 64)
        Ambience.applyForwarded("")
        compare(Theme.fontSizeMedium, 64)
    }
}
