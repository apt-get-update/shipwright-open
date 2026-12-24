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
// Image status as the loader sees it: Loading, Ready, else Error; it is
// reported to the loader as the attached AnimatedLoader.status, so the
// loader swaps the picture in once it is ready. `asynchronous` is the
// loader's (the attached AnimatedLoader.asynchronous).
import QtQuick
import QtQuick.Window
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0 as SilicaPrivate

Image {
    id: wallpaper

    property url imageUrl
    property string wallpaperFilter
    readonly property int wallpaperStatus: status === Image.Loading ? Image.Loading
                                                                    : (status === Image.Ready ? Image.Ready : Image.Error)
    // Both from wallpaperStatus, so they are current before the loader's
    // status (below) is.
    readonly property bool ready: wallpaperStatus === Image.Ready
    readonly property bool _failed: wallpaperStatus === Image.Error

    objectName: "keelImageWallpaper"
    source: imageUrl.toString() !== "" ? "image://silica-square/" + encodeURIComponent(imageUrl.toString()) : ""
    // Silica's Screen, qualified (tst_screen.qml); null while the engine
    // tears down.
    sourceSize.height: KeelSilica.Screen ? KeelSilica.Screen.height : 0
    cache: false
    asynchronous: SilicaPrivate.AnimatedLoader.asynchronous
    smooth: true

    // Reported to the loader from `ready` and `_failed` only, never straight
    // from the picture's status: the loader swaps the item in from inside
    // this binding (synchronously), so everything read at the swap must be
    // up to date by then. A binding on the status next to `ready` could run
    // before `ready` does and swap in an item whose `ready` is still false.
    SilicaPrivate.AnimatedLoader.status: ready ? SilicaPrivate.AnimatedLoader.Ready
                                               : (_failed ? SilicaPrivate.AnimatedLoader.Error
                                                          : SilicaPrivate.AnimatedLoader.Loading)
}
