// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The filtered picture of ThemeImageWallpaper (design/silica-spec/
// 6-background-gpu.adoc, B17 Q6-Q8): a FilteredImage of `host._source` (the
// silica-square crop of the wallpaper), no cache, filtering true, filters
// from Filters by name and colour scheme (ThemeImageWallpaper._filtersFrom).
// Loaded by URL (no qmldir entry), and built only when the filter types
// exist (CMakeLists.txt): without them the Loader fails and
// ThemeImageWallpaper shows the picture unfiltered.
//
// KEEL GAP: native also sets sourceSize.height = Screen.height. Keel's
// FilteredImage has no `sourceSize` property (Qt 6's QQuickImageBase does
// not declare it; Image does), and assigning it made this whole file fail
// to load. The picture is decoded at the square's full side until
// FilteredImage exposes sourceSize (filters builder).
import QtQuick
import Sailfish.Silica.Background 1.0

FilteredImage {
    property Item host

    objectName: "keelFilteredWallpaper"
    source: host ? host._source : ""
    cache: false
    asynchronous: host ? host._asynchronous : true
    smooth: true
    filtering: true
    filters: host ? host._filtersFrom(Filters) : []
}
