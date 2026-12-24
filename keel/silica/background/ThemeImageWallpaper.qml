// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ThemeImageWallpaper (Sailfish.Silica.Background): the app's own wallpaper
// with a filter (Silica's BSD ApplicationWindow: when background.filter is
// not ""; design/silica-spec/6-background-gpu.adoc, section 9 and B17
// Q6-Q8). Natively a FilteredImage (through ThemeWallpaper) with the same
// source, sourceSize, cache and asynchronous rules as ImageWallpaper,
// `filtering` true and the filters of Q6: a non-empty `explicitFilters`, else
// Filters[f + "Dark"/"Light"] (by colour scheme), else Filters[f], else
// Filters.glassBlur, with f = wallpaperFilter or "glassBlur". No overlay
// colour, no material.
//
// Keel: the FilteredImage lives in KeelFilteredWallpaper.qml, built only
// when FilteredImage and the Filters singleton (GlassBlur) are in the tree
// (CMakeLists.txt). When it cannot be loaded, the picture is shown
// unfiltered by a plain Image and `filtered` is false.
// wallpaperStatus: Loading, Ready; Null -> Ready when a sourceItem is set
// (Keel never sets one), else Error. It is reported to the loader as the
// attached AnimatedLoader.status (the loader swaps the picture in once it is
// ready); the pictures load asynchronously when the loader does (the
// attached AnimatedLoader.asynchronous).
import QtQuick
import QtQuick.Window
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0 as SilicaPrivate

Item {
    id: wallpaper

    property url imageUrl
    property string wallpaperFilter
    property var explicitFilters: []
    property int colorScheme: Theme.colorScheme

    readonly property string _source: imageUrl.toString() !== ""
                                      ? "image://silica-square/" + encodeURIComponent(imageUrl.toString()) : ""
    readonly property bool filtered: filteredLoader.status === Loader.Ready
    readonly property Item _picture: filtered ? filteredLoader.item : plain
    readonly property int wallpaperStatus: _picture.status === Image.Loading ? Image.Loading
                                                                             : (_picture.status === Image.Ready ? Image.Ready : Image.Error)
    // Both from wallpaperStatus, so they are current before the loader's
    // status (below) is.
    readonly property bool ready: wallpaperStatus === Image.Ready
    readonly property bool _failed: wallpaperStatus === Image.Error
    readonly property bool _asynchronous: SilicaPrivate.AnimatedLoader.asynchronous

    // Reported to the loader from `ready` and `_failed` only, never straight
    // from the picture's status: the loader swaps the item in from inside
    // this binding (synchronously), so everything read at the swap must be
    // up to date by then. A binding on the status next to `ready` could run
    // before `ready` does and swap in an item whose `ready` is still false.
    SilicaPrivate.AnimatedLoader.status: ready ? SilicaPrivate.AnimatedLoader.Ready
                                               : (_failed ? SilicaPrivate.AnimatedLoader.Error
                                                          : SilicaPrivate.AnimatedLoader.Loading)

    // The filter list for the current name and scheme (`filters` is the
    // Filters singleton, passed in by KeelFilteredWallpaper.qml): a
    // non-empty explicitFilters, else filters[f + "Dark"/"Light"]
    // (LightOnDark 0 -> Dark, DarkOnLight 1 -> Light), else filters[f], else
    // filters.glassBlur, with f = wallpaperFilter or "glassBlur" (B17 Q6).
    function _filterFor(filters, name, scheme) {
        var f = name ? name : "glassBlur"
        var names = filters.filterNames || []
        var variants = [ f + (scheme === 1 ? "Light" : "Dark"), f ]
        for (var i = 0; i < variants.length; ++i) {
            if (names.indexOf(variants[i]) >= 0 && filters[variants[i]])
                return filters[variants[i]]
        }
        return filters.glassBlur
    }
    function _filtersFrom(filters) {
        if (explicitFilters && explicitFilters.length > 0)
            return explicitFilters
        return [ _filterFor(filters, wallpaperFilter, colorScheme) ]
    }

    objectName: "keelThemeImageWallpaper"
    implicitWidth: _picture.implicitWidth
    implicitHeight: _picture.implicitHeight

    Loader {
        id: filteredLoader
        anchors.fill: parent
        source: Qt.resolvedUrl("KeelFilteredWallpaper.qml")
        onLoaded: item.host = wallpaper
    }

    Image {
        id: plain
        anchors.fill: parent
        visible: !wallpaper.filtered
        source: visible ? wallpaper._source : ""
        // Silica's Screen, qualified (an unqualified `Screen` depends on the
        // import order and Qt version: tst_screen.qml); null while the
        // engine tears down.
        sourceSize.height: KeelSilica.Screen ? KeelSilica.Screen.height : 0
        cache: false
        asynchronous: wallpaper._asynchronous
        smooth: true
    }
}
