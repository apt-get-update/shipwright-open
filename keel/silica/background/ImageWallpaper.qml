// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ImageWallpaper (Sailfish.Silica.Background): the app's own wallpaper when
// it sets ApplicationWindow.background.image and background.filter is ""
// (design/silica-spec/6-background-gpu.adoc, section 9 and B17 Q7). A plain
// Image of the silica-square crop of `imageUrl` (section 8), no overlay
// colour, no material: source "image://silica-square/" +
// encodeURIComponent(imageUrl) ("" without an image), sourceSize.height =
// Screen.height, no cache. `wallpaperFilter` is declared, unused, so the
// WallpaperLoader can hand it to every wallpaper. wallpaperStatus maps the
// Image status as the loader sees it: Loading, Ready, else Error.
import QtQuick
import QtQuick.Window

Image {
    id: wallpaper

    property url imageUrl
    property string wallpaperFilter
    readonly property bool ready: status === Image.Ready
    readonly property int wallpaperStatus: status === Image.Loading ? Image.Loading
                                                                    : (status === Image.Ready ? Image.Ready : Image.Error)

    objectName: "keelImageWallpaper"
    source: imageUrl.toString() !== "" ? "image://silica-square/" + encodeURIComponent(imageUrl.toString()) : ""
    sourceSize.height: Screen.height
    cache: false
    asynchronous: true
    smooth: true
}
