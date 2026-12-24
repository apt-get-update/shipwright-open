// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperLoader (Sailfish.Silica.Background): the loader of the app's own
// wallpaper, an AnimatedLoader (Sailfish.Silica.private). Natively it sits
// in the WallpaperWindow under the app window; Keel's desktop stand-in in
// ApplicationWindow uses it too.
//
// * Reloads when `wallpaper` (a Component, or undefined) or `properties`
//   (imageUrl, wallpaperFilter) change: load(wallpaper, "", properties), or
//   load(undefined) when there is no wallpaper. The AnimatedLoader makes the
//   item (asynchronously when `asynchronous`) and swaps it in when the item
//   reports Ready through its attached AnimatedLoader.status.
// * Placement: each item is centred in the loader and scaled by
//   max(width / item.width, height / item.height): it covers the loader,
//   the overflow is cropped. Implicit size: a square, side = the larger of
//   min(w, h) of the item and of the replaced item (so an unanchored loader
//   gives scale 1 to one item, and during a cross-fade between two sizes the
//   smaller one is scaled up to the larger square).
// * The loader handles no `animate` itself: its owner does (raise the
//   window for a first wallpaper, lower it + a 1000 ms pause for a removal,
//   animateOpacity() for a replacement), binds `animating` (e.g.
//   opacityAnimationRunning || the pause), `asynchronous` and
//   `transitionEnabled` (the app's window is visible), and calls
//   completeOpacityAnimation() on completeAnimation.
// * animateOpacity(): the new item fades 0 -> 1 over the replaced one; with
//   no new item, the replaced item fades 1 -> 0. A FadeAnimation (opacity,
//   Easing.InOutQuad) of 800 ms. opacityAnimationRunning: that fade runs.
import QtQuick
import Sailfish.Silica 1.0 as Silica
import Sailfish.Silica.private 1.0 as SilicaPrivate

SilicaPrivate.AnimatedLoader {
    id: loader

    property var wallpaper
    property var properties: ({})
    readonly property bool opacityAnimationRunning: opacityAnimation.running || _restartingOpacity

    // Keel: true while animateOpacity() ends one fade and starts the next,
    // so opacityAnimationRunning (and an `animating` bound to it) does not
    // drop for a moment, which would end the swap and drop the replaced item.
    property bool _restartingOpacity
    property bool _completed

    implicitWidth: Math.max(_side(item), _side(replacedItem))
    implicitHeight: implicitWidth

    function animateOpacity() {
        var target = item ? item : replacedItem
        if (!target)
            return
        var fadeIn = target === item
        _restartingOpacity = true
        // A fade still running (a replacement during a cross-fade) ends at
        // its end value: the item it showed stays fully drawn under the new
        // one.
        opacityAnimation.complete()
        opacityAnimation.stop()
        opacityAnimation.target = target
        opacityAnimation.from = fadeIn ? 0 : 1
        opacityAnimation.to = fadeIn ? 1 : 0
        target.opacity = opacityAnimation.from
        opacityAnimation.start()
        _restartingOpacity = false
    }

    function completeOpacityAnimation() {
        opacityAnimation.complete()
    }

    function _side(i) {
        return i ? Math.min(i.width, i.height) : 0
    }

    function _place(i) {
        i.x = Qt.binding(function() { return (loader.width - i.width) / 2 })
        i.y = Qt.binding(function() { return (loader.height - i.height) / 2 })
        i.transformOrigin = Item.Center
        i.scale = Qt.binding(function() {
            return i.width > 0 && i.height > 0 ? Math.max(loader.width / i.width, loader.height / i.height) : 1
        })
    }

    function _reload() {
        if (wallpaper)
            load(wallpaper, "", properties ? properties : ({}))
        else
            load(undefined)
    }

    // The first load is the AnimatedLoader's own, inside its completion;
    // later changes each ask for a load (coalesced into one polish).
    onAboutToComplete: {
        _completed = true
        _reload()
    }
    onWallpaperChanged: if (_completed) _reload()
    onPropertiesChanged: if (_completed) _reload()
    onInitializeItem: function(newItem) { loader._place(newItem) }

    Silica.FadeAnimation {
        id: opacityAnimation
        objectName: "keelWallpaperOpacityAnimation"
        duration: 800
        easing.type: Easing.InOutQuad
    }
}
