// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ThemeWallpaper (Sailfish.Silica.Background): a FilteredImage that blurs
// its picture with the theme's wallpaper filter (design/silica-spec/
// 6-background-gpu.adoc, section 1, 24/12 list, and section 9, ANSWERED B17
// Q6 "Which one a wallpaper uses"): with f = `wallpaperFilter`, or
// "glassBlur" when it is empty, and the item's palette.colorScheme
// (LightOnDark 0 -> "Dark", DarkOnLight 1 -> "Light"): Filters[f + suffix],
// else Filters[f], else Filters.glassBlur. A non-empty `explicitFilters`
// list replaces the lookup. `filtering` is written true, so it no longer
// follows visibility. No overlay colour, no material.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

FilteredImage {
    id: wallpaper

    property string wallpaperFilter
    property var explicitFilters: []
    /*override*/ readonly property SilicaPrivate.Palette palette: SilicaPrivate.Palette {}

    function _filterFor(name, scheme) {
        var f = name ? name : "glassBlur"
        var names = Filters.filterNames || []
        var variants = [ f + (scheme === 1 ? "Light" : "Dark"), f ]
        for (var i = 0; i < variants.length; ++i) {
            if (names.indexOf(variants[i]) >= 0 && Filters[variants[i]])
                return Filters[variants[i]]
        }
        return Filters.glassBlur
    }

    filtering: true
    filters: explicitFilters && explicitFilters.length > 0
             ? explicitFilters
             : [ _filterFor(wallpaperFilter, palette.colorScheme) ]
}
