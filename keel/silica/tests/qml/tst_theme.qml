// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
// Theme API: values, methods and enumerations; Screen; Keel.Ambience
// defaults (no ambience in the environment).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Keel 1.0
import Sailfish.Silica 1.0 as Silica

TestCase {
    id: themeTest
    name: "Theme"

    function colorEqual(a, b) {
        return Qt.colorEqual(a, b)
    }

    function test_default_ambience() {
        compare(Theme.colorScheme, Theme.LightOnDark)
        compare(Theme.LightOnDark, 0)
        compare(Theme.DarkOnLight, 1)
        verify(colorEqual(Theme.primaryColor, "#ffffff"))
        // Sailfish's stock dark ambiences all use #bababa.
        verify(colorEqual(Theme.secondaryColor, "#bababa"))
        // Keel's own default ambience (keel/silica/ambience/).
        verify(colorEqual(Theme.highlightColor, "#7fd8ff"))
        verify(Theme.secondaryHighlightColor.hslLightness < Theme.highlightColor.hslLightness)
        verify(Theme.highlightDimmerColor.hslLightness < Theme.secondaryHighlightColor.hslLightness)
        compare(Theme.highlightBackgroundOpacity, 0.3)
        verify(colorEqual(Theme.lightPrimaryColor, "white"))
        verify(colorEqual(Theme.darkPrimaryColor, "black"))
        compare(Ambience.source, "defaults")
        compare(Ambience.pixelRatio, 0)
    }

    function test_geometry() {
        compare(Theme.pixelRatio, 1.0)
        compare(Theme.paddingSmall, 6)
        compare(Theme.paddingMedium, 12)
        compare(Theme.paddingLarge, 24)
        // horizontalPageMargin: test_horizontal_page_margin.
        verify(Theme.itemSizeExtraSmall < Theme.itemSizeSmall)
        verify(Theme.itemSizeSmall < Theme.itemSizeMedium)
        verify(Theme.itemSizeMedium < Theme.itemSizeLarge)
        verify(Theme.itemSizeLarge < Theme.itemSizeExtraLarge)
        verify(Theme.itemSizeExtraLarge < Theme.itemSizeHuge)
        verify(Theme.iconSizeExtraSmall < Theme.iconSizeSmall)
        verify(Theme.iconSizeSmall < Theme.iconSizeSmallPlus)
        verify(Theme.iconSizeSmallPlus < Theme.iconSizeMedium)
        verify(Theme.iconSizeMedium < Theme.iconSizeLarge)
        verify(Theme.iconSizeLarge < Theme.iconSizeExtraLarge)
        verify(Theme.fontSizeTiny < Theme.fontSizeExtraSmall)
        verify(Theme.fontSizeExtraSmall < Theme.fontSizeSmall)
        verify(Theme.fontSizeSmall < Theme.fontSizeMedium)
        verify(Theme.fontSizeMedium < Theme.fontSizeLarge)
        verify(Theme.fontSizeLarge < Theme.fontSizeExtraLarge)
        verify(Theme.fontSizeExtraLarge < Theme.fontSizeHuge)
        compare(Theme.fontSizeMediumBase, Theme.fontSizeMedium)
        verify(Theme.buttonWidthTiny < Theme.buttonWidthExtraSmall)
        verify(Theme.buttonWidthSmall < Theme.buttonWidthMedium)
        verify(Theme.coverSizeSmall.width < Theme.coverSizeLarge.width)
        verify(Theme.flickDeceleration > 0)
        // Jolla's speed at every ratio, not only the measured 1.5.
        compare(Theme.maximumFlickVelocity, 7500 * Theme.pixelRatio)
        verify(Theme.startDragDistance > 0)
        verify(Theme.opacityFaint < Theme.opacityLow && Theme.opacityLow < Theme.opacityHigh
               && Theme.opacityHigh < Theme.opacityOverlay)
        verify(Theme.fontFamily.length > 0 && Theme.fontFamilyHeading.length > 0)
    }

    // Silica's scaled sizes: the base times pixelRatio, rounded to an even
    // number (unrounded at ratio 1).
    function evenScale(v) {
        var r = Theme.pixelRatio
        return r === 1 ? v : 2 * Math.round(v * r / 2)
    }

    function test_line_width() {
        compare(Theme._lineWidth, evenScale(2))
    }

    // Silica's default 37, scaled like the other sizes.
    function test_page_stack_indicator_width() {
        compare(Theme.pageStackIndicatorWidth, evenScale(37))
    }

    // Qt's own drags (Flickable, MouseArea) start where Silica's do.
    function test_style_hint_drag_distance() {
        compare(Qt.styleHints.startDragDistance, Theme.startDragDistance)
    }

    function test_font_size_bases() {
        compare(Theme.fontSizeTinyBase, evenScale(20))
        compare(Theme.fontSizeExtraSmallBase, evenScale(24))
        compare(Theme.fontSizeSmallBase, evenScale(28))
        compare(Theme.fontSizeMediumBase, evenScale(32))
        compare(Theme.fontSizeLargeBase, evenScale(40))
        compare(Theme.fontSizeExtraLargeBase, evenScale(50))
        compare(Theme.fontSizeHugeBase, evenScale(64))
    }

    // On phones (Screen.sizeCategory under Large) 24 px per 540 px of screen
    // width, even, with no floor; on larger screens twice paddingLarge.
    function test_horizontal_page_margin() {
        if (Silica.Screen.sizeCategory < Silica.Screen.Large)
            compare(Theme.horizontalPageMargin, 2 * Math.round(24 * Silica.Screen.width / 540 / 2))
        else
            compare(Theme.horizontalPageMargin, 2 * Theme.paddingLarge)
    }

    // buttonWidthTiny is itemSizeExtraSmall. On phones the others follow the
    // screen width less the page margins and padding (Medium and Large at
    // least their scaled defaults); on larger screens the scaled defaults.
    function test_button_widths() {
        compare(Theme.buttonWidthTiny, Theme.itemSizeExtraSmall)
        if (Silica.Screen.sizeCategory < Silica.Screen.Large) {
            var room = Silica.Screen.width - 2 * Theme.horizontalPageMargin
            var p = Theme.paddingLarge
            var small = Math.floor((room - p) / 2)
            compare(Theme.buttonWidthSmall, small)
            compare(Theme.buttonWidthExtraSmall, Math.floor((room - 2 * p) / 3))
            compare(Theme.buttonWidthMedium, Math.max(small + 2 * p, evenScale(292)))
            compare(Theme.buttonWidthLarge, Math.max(small + 4 * p, evenScale(444)))
        } else {
            compare(Theme.buttonWidthExtraSmall, evenScale(148))
            compare(Theme.buttonWidthSmall, evenScale(234))
            compare(Theme.buttonWidthMedium, evenScale(292))
            compare(Theme.buttonWidthLarge, evenScale(444))
        }
    }

    function test_dp() {
        compare(Theme.dp(10), 10 * Theme.pixelRatio)
    }

    function test_rgba() {
        var c = Theme.rgba("#ff0000", 0.5)
        compare(c.r, 1)
        compare(c.g, 0)
        fuzzyCompare(c.a, 0.5, 0.01)
        var w = Theme.rgba(Theme.primaryColor, Theme.opacityLow)
        fuzzyCompare(w.a, 0.4, 0.01)
        compare(w.r, 1)
        // Replaces, not multiplies, an existing alpha.
        fuzzyCompare(Theme.rgba(Theme.secondaryColor, 1.0).a, 1.0, 0.01)
    }

    function test_highlightText() {
        compare(Theme.highlightText("Hello World", "world", "#ff0000"),
                "Hello <font color=\"#ff0000\">World</font>")
        compare(Theme.highlightText("a<b>&", "", "red"), "a&lt;b&gt;&amp;")
        compare(Theme.highlightText("abab", "b", "#00ff00"),
                "a<font color=\"#00ff00\">b</font>a<font color=\"#00ff00\">b</font>")
        compare(Theme.highlightText("x<y", "<", "#000000"), "x<font color=\"#000000\">&lt;</font>y")
    }

    function test_iconForMimeType() {
        compare(Theme.iconForMimeType("application/pdf"), "image://theme/icon-m-file-pdf")
        compare(Theme.iconForMimeType("image/png"), "image://theme/icon-m-file-image")
        compare(Theme.iconForMimeType("audio/mpeg"), "image://theme/icon-m-file-audio")
        compare(Theme.iconForMimeType("inode/directory"), "image://theme/icon-m-file-folder")
        compare(Theme.iconForMimeType("text/vcard"), "image://theme/icon-m-file-vcard")
        compare(Theme.iconForMimeType("application/vnd.oasis.opendocument.spreadsheet"),
                "image://theme/icon-m-file-spreadsheet")
        compare(Theme.iconForMimeType("application/x-unknown"), "image://theme/icon-m-file-other")
    }

    function test_derived_colors() {
        var h = Theme.highlightFromColor("#000040", Theme.LightOnDark)
        verify(Qt.lighter(h, 1.0).hslLightness > 0.3)
        var s = Theme.secondaryHighlightFromColor("#5cb8ff", Theme.LightOnDark)
        verify(Qt.lighter(s, 1.0).hslLightness < Qt.lighter("#5cb8ff", 1.0).hslLightness)
        var d = Theme.highlightDimmerFromColor("#5cb8ff", Theme.LightOnDark)
        verify(Qt.lighter(d, 1.0).hslLightness < Qt.lighter(s, 1.0).hslLightness)
        verify(Theme.highlightBackgroundFromColor("#5cb8ff", Theme.DarkOnLight) !== "")
    }

    // Silica's HSV rules: the input's hue at a fixed saturation and value
    // (design/silica-spec/3-look.adoc "Colour derivation formulas"); a grey
    // stays a grey of that value.
    function sameRgb(a, b) {
        var x = Qt.lighter(a, 1.0), y = Qt.lighter(b, 1.0)
        return Math.abs(x.r - y.r) * 255 <= 1 && Math.abs(x.g - y.g) * 255 <= 1
                && Math.abs(x.b - y.b) * 255 <= 1
    }

    function hsv(input, s, v) {
        var c = Qt.lighter(input, 1.0)
        return c.hsvHue < 0 ? Qt.rgba(v, v, v, 1) : Qt.hsva(c.hsvHue, s, v, 1)
    }

    function test_hsv_derived_colors_data() {
        return [
            { tag: "dark blue", color: "#336699" },
            { tag: "default highlight", color: "#7fd8ff" },
            { tag: "water", color: "#7ff0fe" },
            { tag: "light ambience", color: "#004c99" },
            { tag: "red", color: "#ff0000" },
            { tag: "grey", color: "#808080" },
        ]
    }

    function test_hsv_derived_colors(data) {
        var b = Theme.highlightBackgroundFromColor(data.color, Theme.LightOnDark)
        verify(sameRgb(b, hsv(data.color, 1.0, 0.9)), "background light-on-dark " + b)
        b = Theme.highlightBackgroundFromColor(data.color, Theme.DarkOnLight)
        verify(sameRgb(b, hsv(data.color, 1.0, 1.0)), "background dark-on-light " + b)
        var d = Theme.highlightDimmerFromColor(data.color, Theme.LightOnDark)
        verify(sameRgb(d, hsv(data.color, 1.0, 0.2)), "dimmer light-on-dark " + d)
        d = Theme.highlightDimmerFromColor(data.color, Theme.DarkOnLight)
        verify(sameRgb(d, hsv(data.color, 0.6, 0.9)), "dimmer dark-on-light " + d)
    }

    // Silica's highlightFromColor keeps only the input's hue (ColorLookup:
    // value 255, saturation 127, or 102..127 over hues 210..270, on dark
    // ambiences; HSV(h, 255, 153) on light ones), opaque; a grey stays as it
    // is. secondaryHighlightFromColor scales the input by 197/255 (+ 58 on
    // light ambiences). design/silica-spec/3-look.adoc, B12 Theme Q1, Q4.
    function test_highlight_from_color_native() {
        compare(String(Theme.highlightFromColor("#40800000", Theme.LightOnDark)), "#ff8080")
        compare(String(Theme.highlightFromColor("#ffc0c0", Theme.LightOnDark)), "#ff8080")
        compare(String(Theme.highlightFromColor("#0000ff", Theme.LightOnDark)), "#8d8dff")
        compare(String(Theme.highlightFromColor("#ff0000", Theme.DarkOnLight)), "#990000")
        compare(String(Theme.highlightFromColor("#80808080", Theme.LightOnDark)), "#80808080")
        compare(String(Theme.secondaryHighlightFromColor("#7ff0fe", Theme.LightOnDark)), "#62b9c4")
        compare(String(Theme.secondaryHighlightFromColor("#ffad80", Theme.LightOnDark)), "#c58562")
        compare(String(Theme.secondaryHighlightFromColor("#0055aa", Theme.DarkOnLight)), "#3a7bbd")
    }

    // Silica's HSV helpers drop the input's alpha.
    function test_hsv_helpers_opaque() {
        compare(Theme.highlightBackgroundFromColor("#407ff0fe", Theme.LightOnDark).a, 1)
        compare(Theme.highlightDimmerFromColor("#407ff0fe", Theme.DarkOnLight).a, 1)
        compare(String(Theme.highlightBackgroundFromColor("#00c8c8c8", Theme.LightOnDark)), "#e6e6e6")
    }

    // Measured on the phone (Jolla ambience, LightOnDark; design/silica-spec/
    // phone-values.adoc "Probe theme"): the overlay background is opaque
    // black, and Theme has a backgroundGlowColor, transparent black.
    function test_overlay_background_native() {
        var o = Theme.overlayBackgroundColor
        compare([o.r, o.g, o.b, o.a], [0, 0, 0, 1])
    }

    function test_background_glow_native() {
        var g = Theme.backgroundGlowColor
        verify(g !== undefined, "Theme.backgroundGlowColor is undefined")
        compare([g.r, g.g, g.b, g.a], [0, 0, 0, 0])
    }

    // Silica's ambience pictures on Theme (0-api-reference Silica::Theme;
    // 3-look.adoc "Theme.patternImage default"): backgroundImage is the
    // ambience's app picture, else Silica's default wallpaper file;
    // _homeBackgroundImage the home picture, else empty.
    function test_background_image_properties() {
        compare(Theme._backgroundImage, "")
        compare(String(Theme.backgroundImage),
                "file:///usr/share/themes/sailfish-default/silica/images/wallpaper.jpg")
        verify(Theme._homeBackgroundImage !== undefined, "Theme._homeBackgroundImage is undefined")
        compare(String(Theme._homeBackgroundImage), "")
    }

    // Palette.backgroundGlowColor on a dark ambience (3-look.adoc B18):
    // transparent black like Theme's, also on a palette with a highlight of
    // its own (it was the highlight: Switch/TextSwitch/page-stack glows got a
    // highlight halo). A written glow is copied by children that write
    // neither scheme nor highlight; one that writes its highlight takes the
    // scheme default instead (B18 Palette role values, 3-look.adoc 538-557).
    // The parent is a SilicaControl: only a Control or MouseArea is a palette
    // source, a plain SilicaItem ancestor is skipped (4-text-input.adoc 152, 672).
    function test_palette_background_glow_native() {
        var o = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaControl { "
                                   + "property alias inner: inner; property alias plain: plain; "
                                   + "SilicaItem { id: inner; palette.highlightColor: \"#ff0000\" } "
                                   + "SilicaItem { id: plain } }",
                                   themeTest, "glowprobe")
        var g = o.palette.backgroundGlowColor
        compare([g.r, g.g, g.b, g.a], [0, 0, 0, 0])
        g = o.inner.palette.backgroundGlowColor
        compare([g.r, g.g, g.b, g.a], [0, 0, 0, 0])
        // Still a writable role, inherited as is by a plain child.
        o.palette.backgroundGlowColor = "#00ff00"
        verify(Qt.colorEqual(o.plain.palette.backgroundGlowColor, "#00ff00"),
               "plain " + o.plain.palette.backgroundGlowColor)
        g = o.inner.palette.backgroundGlowColor
        compare([g.r, g.g, g.b, g.a], [0, 0, 0, 0])
        o.palette.backgroundGlowColor = undefined
        g = o.palette.backgroundGlowColor
        compare(g.a, 0)
        o.destroy()
    }

    // DarkOnLight: the glow default is the highlight itself, opaque
    // (3-look.adoc B18); here seeded with the palette's own highlight.
    function test_palette_background_glow_dark_on_light() {
        var o = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaItem { "
                                   + "palette.colorScheme: Theme.DarkOnLight; palette.highlightColor: \"#80ff0000\" }",
                                   themeTest, "glowlightprobe")
        var g = o.palette.backgroundGlowColor
        compare([g.r, g.g, g.b, g.a], [1, 0, 0, 1])
        o.destroy()
    }

    function nearRgba(got, want, what) {
        var d = Math.max(Math.abs(got.r - want[0]), Math.abs(got.g - want[1]), Math.abs(got.b - want[2]),
                         Math.abs(got.a - want[3]))
        verify(d <= 1.5 / 255, what + ": " + [got.r, got.g, got.b, got.a] + " vs " + want)
    }

    // _coverOverlayColor (3-look.adoc B18): HSV(highlight hue, 1.0, 0.4) at
    // alpha 0.5 on LightOnDark, HSV(hue, 0.5, 1.0) at alpha 0.3 on
    // DarkOnLight; a grey highlight gives a grey of that value.
    function test_cover_overlay_color() {
        verify(Theme._coverOverlayColor !== undefined, "Theme._coverOverlayColor is undefined")
        var h = Qt.lighter(Theme.highlightColor, 1.0)
        var want = Qt.hsva(h.hsvHue, 1.0, 0.4, 0.5)
        nearRgba(Theme._coverOverlayColor, [want.r, want.g, want.b, 0.5], "Theme")
        var o = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaItem { "
                                   + "property alias dark: dark; property alias light: light; property alias grey: grey; "
                                   + "SilicaItem { id: dark; palette.highlightColor: \"#ff0000\" } "
                                   + "SilicaItem { id: light; palette.colorScheme: Theme.DarkOnLight; palette.highlightColor: \"#ff0000\" } "
                                   + "SilicaItem { id: grey; palette.highlightColor: \"#808080\" } }",
                                   themeTest, "coverprobe")
        nearRgba(o.palette._coverOverlayColor, [want.r, want.g, want.b, 0.5], "inherited palette")
        nearRgba(o.dark.palette._coverOverlayColor, [0.4, 0, 0, 0.5], "red LightOnDark")
        nearRgba(o.light.palette._coverOverlayColor, [1, 0.5, 0.5, 0.3], "red DarkOnLight")
        nearRgba(o.grey.palette._coverOverlayColor, [0.4, 0.4, 0.4, 0.5], "grey LightOnDark")
        o.destroy()
    }

    // Silica's ColorLookup remap rounds once (fused multiply-add, 3-look.adoc
    // B16 Theme Q2): one below the seed at some hues, e.g. 3 (126/254),
    // 20 (126/255) and 224 (107/254), where L + t (U - L) kept 127/255.
    function test_highlight_from_color_fused_rounding() {
        compare(String(Theme.highlightFromColor("#ff5500", Theme.LightOnDark)), "#ffab81")
        compare(String(Theme.highlightFromColor("#ff0d00", Theme.LightOnDark)), "#fe8780")
        compare(String(Theme.highlightFromColor("#0044ff", Theme.LightOnDark)), "#93b0fe")
        // Hue 197 (the phone probe's #80d9ff) is the same in both forms.
        compare(String(Theme.highlightFromColor("#80d9ff", Theme.LightOnDark)), "#80dbff")
    }

    // The phone probe's *FromColor table (theme-native-1.json), within
    // 0.003 per channel: opaque test colours, and the same at alpha 0.5
    // (alpha 1 out, except a grey through highlight/secondaryHighlight,
    // which keeps 0.5).
    function test_from_color_phone_table_data() {
        var L = Theme.LightOnDark, D = Theme.DarkOnLight
        var rows = [
            ["#80d9ff", L, [0.502, 0.8589, 1], [0.3843, 0.6549, 0.7725], [0, 0.6308, 0.9], [0, 0.1402, 0.2], false],
            ["#80d9ff", D, [0, 0.43, 0.6], [0.6118, 0.8824, 1], [0, 0.7008, 1], [0.36, 0.7385, 0.9], false],
            ["#ff0000", L, [1, 0.502, 0.502], [0.7725, 0, 0], [0.9, 0, 0], [0.2, 0, 0], false],
            ["#ff0000", D, [0.6, 0, 0], [1, 0.2275, 0.2275], [1, 0, 0], [0.9, 0.36, 0.36], false],
            ["#808080", L, [0.502, 0.502, 0.502], [0.3843, 0.3843, 0.3843], [0.9, 0.9, 0.9], [0.2, 0.2, 0.2], true],
            ["#808080", D, [0.502, 0.502, 0.502], [0.6118, 0.6118, 0.6118], [1, 1, 1], [0.9, 0.9, 0.9], true],
        ]
        var out = []
        for (var i = 0; i < rows.length; ++i) {
            var r = rows[i]
            var c = Qt.lighter(r[0], 1.0)
            var tag = r[0] + (r[1] === D ? " DarkOnLight" : " LightOnDark")
            out.push({ tag: tag, color: c, scheme: r[1], h: r[2], s: r[3], b: r[4], d: r[5], grey: r[6], half: false })
            out.push({ tag: tag + " @0.5", color: Qt.rgba(c.r, c.g, c.b, 0.5), scheme: r[1],
                       h: r[2], s: r[3], b: r[4], d: r[5], grey: r[6], half: true })
        }
        return out
    }

    function near(got, rgb, a, what) {
        var d = Math.max(Math.abs(got.r - rgb[0]), Math.abs(got.g - rgb[1]), Math.abs(got.b - rgb[2]),
                         Math.abs(got.a - a))
        verify(d <= 0.003, what + ": " + [got.r, got.g, got.b, got.a] + " vs " + rgb + "," + a)
    }

    function test_from_color_phone_table(data) {
        var keptAlpha = data.half && data.grey ? 0.5 : 1
        near(Theme.highlightFromColor(data.color, data.scheme), data.h, keptAlpha, "highlight")
        near(Theme.secondaryHighlightFromColor(data.color, data.scheme), data.s, keptAlpha, "secondaryHighlight")
        near(Theme.highlightBackgroundFromColor(data.color, data.scheme), data.b, 1, "highlightBackground")
        near(Theme.highlightDimmerFromColor(data.color, data.scheme), data.d, 1, "highlightDimmer")
    }

    // A palette with its own highlight colour and scheme derives the other
    // highlight colours through Keel.Ambience's helpers (whose scheme argument
    // the Rust bridge declares as ::std::int32_t: looked up by signature
    // "(QString,int)" they were "No such method" and the colours invalid).
    function test_palette_derived_colors() {
        var o = Qt.createQmlObject("import Sailfish.Silica 1.0; SilicaItem { "
                                   + "palette.highlightColor: \"#ff0000\"; palette.colorScheme: Theme.DarkOnLight }",
                                   themeTest, "paletteprobe")
        verify(Qt.colorEqual(o.palette.secondaryHighlightColor,
                             Theme.secondaryHighlightFromColor("#ff0000", Theme.DarkOnLight)))
        verify(Qt.colorEqual(o.palette.highlightBackgroundColor,
                             Theme.highlightBackgroundFromColor("#ff0000", Theme.DarkOnLight)))
        verify(Qt.colorEqual(o.palette.highlightDimmerColor,
                             Theme.highlightDimmerFromColor("#ff0000", Theme.DarkOnLight)))
        verify(o.palette.secondaryHighlightColor.a > 0)
        o.destroy()
    }

    function test_presence() {
        verify(!Qt.colorEqual(Theme.presenceColor(Theme.PresenceAvailable), Theme.presenceColor(Theme.PresenceBusy)))
        compare(Theme.PresenceOffline, 3)
    }

    function test_screen() {
        // Qualified: unqualified `Screen` is Qt Quick's (see COMPATIBILITY.md).
        verify(Silica.Screen.width <= Silica.Screen.height)
        fuzzyCompare(Silica.Screen.widthRatio, Silica.Screen.width / 540, 0.001)
        verify(Silica.Screen.sizeCategory >= Silica.Screen.Small
               && Silica.Screen.sizeCategory <= Silica.Screen.ExtraLarge)
        compare(Silica.Screen.Large, 2)
        // Qt Quick's Screen still answers width/height with Silica imported.
        verify(Screen.width > 0 && Screen.height > 0)
    }

    function test_clipboard() {
        Clipboard.text = "keel clipboard"
        compare(Clipboard.text, "keel clipboard")
        verify(Clipboard.hasText)
    }

    function test_shell_defaults() {
        verify(!Shell.underShell)
        verify(!Shell.connected)
        verify(!Shell.coverEnabled)
        compare(Shell.coverTitle, "keel:cover")
    }
}
