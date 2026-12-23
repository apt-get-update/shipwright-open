// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperLoader (Sailfish.Silica.Background): shows the app's own
// wallpaper and cross-fades a new one in. Natively a proprietary
// AnimatedLoader inside the WallpaperWindow; Keel's stand-in, from
// design/silica-spec/6-background-gpu.adoc, B17 Q7:
//
// * Reloads when `wallpaper` (a Component, or undefined) or `properties`
//   (imageUrl, wallpaperFilter) change: the new item is made from
//   `wallpaper` with `properties`.
// * Placement: each item is centred in the loader and scaled by
//   max(width / item.width, height / item.height), filling it and
//   cropping the overflow. Implicit size: a square, side = the larger of
//   min(w, h) of the item and of the replaced item.
// * First wallpaper (nothing shown before): no fade. Replace: the new item
//   fades 0 -> 1 over the old one; wallpaper removed: the old item fades
//   1 -> 0 (natively the window is also lowered with a 1000 ms pause: Keel
//   draws in the app window, the pause still holds `animating`). Fade:
//   opacity, Easing.InOutQuad, 800 ms. `animating`: the fade or the pause
//   runs. Transitions only while the app's window is visible
//   (`transitionsEnabled`); otherwise the change is immediate.
import QtQuick
import QtQuick.Window

Item {
    id: loader

    property var wallpaper
    property var properties: ({})
    property bool transitionsEnabled: Window.window ? Window.window.visible : false
    property Item item
    property Item replacedItem
    readonly property bool animating: fadeIn.running || fadeOut.running || pause.running
    readonly property int fadeDuration: 800

    signal transitionComplete()

    implicitWidth: Math.max(_side(item), _side(replacedItem))
    implicitHeight: implicitWidth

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

    function _finish() {
        if (replacedItem) {
            replacedItem.destroy()
            replacedItem = null
        }
        transitionComplete()
    }

    function _key(p) {
        var parts = []
        for (var k in (p || {}))
            parts.push(k + "=" + String(p[k]))
        return parts.sort().join("\n")
    }

    property var _shownWallpaper
    property string _shownKey

    function _reload() {
        // Coalesced (Qt.callLater): wallpaper and properties change together.
        var key = _key(properties)
        if (wallpaper === _shownWallpaper && key === _shownKey)
            return
        _shownWallpaper = wallpaper
        _shownKey = key
        fadeIn.stop()
        fadeOut.stop()
        pause.stop()
        if (replacedItem) {
            replacedItem.destroy()
            replacedItem = null
        }
        if (item)
            item.opacity = 1
        var old = item
        var next = wallpaper ? wallpaper.createObject(loader, properties || {}) : null
        if (next)
            _place(next)
        item = next
        if (!old)
            return                    // first wallpaper: no fade
        if (!transitionsEnabled) {
            old.destroy()
            return
        }
        replacedItem = old
        if (next) {
            next.opacity = 0
            fadeIn.target = next
            fadeIn.start()
        } else {
            fadeOut.target = old
            fadeOut.start()
            pause.start()
        }
    }

    onWallpaperChanged: Qt.callLater(_reload)
    onPropertiesChanged: Qt.callLater(_reload)
    Component.onCompleted: _reload()

    NumberAnimation {
        id: fadeIn
        property: "opacity"
        from: 0
        to: 1
        duration: loader.fadeDuration
        easing.type: Easing.InOutQuad
        onFinished: loader._finish()
    }
    NumberAnimation {
        id: fadeOut
        property: "opacity"
        from: 1
        to: 0
        duration: loader.fadeDuration
        easing.type: Easing.InOutQuad
        onFinished: if (!pause.running) loader._finish()
    }
    PauseAnimation {
        id: pause
        duration: 1000
        onFinished: if (!fadeOut.running) loader._finish()
    }
}
