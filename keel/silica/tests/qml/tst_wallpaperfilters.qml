// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ThemeImageWallpaper's filters, against design/silica-spec/
// 6-background-gpu.adoc, B17 Q6-Q8: a FilteredImage of the silica-square
// crop, no cache, filtering true; filters = a non-empty explicitFilters, else
// Filters[f + "Dark"/"Light"] by colour scheme, else Filters[f], else
// Filters.glassBlur (f = wallpaperFilter or "glassBlur"). Needs FilteredImage
// and the Filters singleton (the filters patch): skipped without them, and
// then ThemeImageWallpaper shows its picture unfiltered (checked here).
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 100
    height: 100

    TestCase {
        id: test
        name: "WallpaperFilters"
        when: windowShown

        property var filters: null

        function initTestCase() {
            try {
                filters = Qt.createQmlObject("import QtQuick; import Sailfish.Silica.Background 1.0; "
                                             + "QtObject { property var f: Filters }", test).f
            } catch (e) {
                filters = null
            }
        }

        function requireFilters() {
            if (!filters)
                skip("Keel built without FilteredImage / Filters")
        }

        function themeWallpaper(props) {
            var w = Qt.createQmlObject("import Sailfish.Silica.Background 1.0; ThemeImageWallpaper { }", root)
            for (var k in props)
                w[k] = props[k]
            return w
        }

        function test_without_filters_unfiltered() {
            if (filters)
                skip("filter types present")
            ignoreWarning(/KeelFilteredWallpaper/)
            var w = themeWallpaper({ "imageUrl": Qt.resolvedUrl("data/square-wide.png") })
            compare(w.filtered, false)
            tryVerify(function() { return w.ready })
            w.destroy()
        }

        function test_choice_by_name_and_scheme() {
            requireFilters()
            var w = themeWallpaper({})
            compare(w._filterFor(filters, "", Theme.LightOnDark), filters.glassBlurDark)
            compare(w._filterFor(filters, "glassBlur", Theme.LightOnDark), filters.glassBlurDark)
            compare(w._filterFor(filters, "glassBlur", Theme.DarkOnLight), filters.glassBlurLight)
            // No "glassBlurDarkDark": the name itself.
            compare(w._filterFor(filters, "glassBlurDark", Theme.LightOnDark), filters.glassBlurDark)
            compare(w._filterFor(filters, "glassBlurDark", Theme.DarkOnLight), filters.glassBlurDark)
            // Unknown name: glassBlur.
            compare(w._filterFor(filters, "unknown", Theme.LightOnDark), filters.glassBlur)
            w.destroy()
        }

        function test_theme_wallpaper_filtered_picture() {
            requireFilters()
            var url = Qt.resolvedUrl("data/square-wide.png")
            var w = themeWallpaper({ "imageUrl": url, "wallpaperFilter": "glassBlur", "colorScheme": Theme.LightOnDark })
            tryVerify(function() { return w.filtered })
            var picture = w._picture
            compare(picture.objectName, "keelFilteredWallpaper")
            compare(picture.source.toString(), "image://silica-square/" + encodeURIComponent(url.toString()))
            compare(picture.cache, false)
            compare(picture.filtering, true)
            compare(picture.filters.length, 1)
            compare(picture.filters[0], filters.glassBlurDark)
            w.colorScheme = Theme.DarkOnLight
            compare(picture.filters[0], filters.glassBlurLight)
            // A non-empty explicitFilters list replaces the lookup.
            w.explicitFilters = [ filters.glassBlur ]
            compare(picture.filters[0], filters.glassBlur)
            tryVerify(function() { return w.ready })
            // No image: no source.
            w.imageUrl = ""
            compare(picture.source.toString(), "")
            w.destroy()
        }
    }
}
