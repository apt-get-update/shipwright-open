// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The filtered picture of ThemeImageWallpaper (design/silica-spec/
// 6-background-gpu.adoc, B17 Q6-Q8): a FilteredImage of `host._source` (the
// silica-square crop of the wallpaper), sourceSize.height = Screen.height,
// no cache, filtering true, filters from Filters by name and colour scheme
// (ThemeImageWallpaper._filtersFrom). Loaded by URL (no qmldir entry), and
// built only when the filter types exist (CMakeLists.txt): without them the
// Loader fails and ThemeImageWallpaper shows the picture unfiltered.
import QtQuick
import QtQuick.Window
import Sailfish.Silica.Background 1.0

FilteredImage {
    property Item host

    objectName: "keelFilteredWallpaper"
    source: host ? host._source : ""
    sourceSize.height: Screen.height
    cache: false
    asynchronous: true
    smooth: true
    filtering: true
    filters: host ? host._filtersFrom(Filters) : []
}
