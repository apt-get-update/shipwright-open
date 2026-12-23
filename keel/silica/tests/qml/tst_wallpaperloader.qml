// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperLoader (Sailfish.Silica.Background, Keel's stand-in), against
// design/silica-spec/6-background-gpu.adoc, B17 Q7: reload on `wallpaper`
// or `properties` change (made with those properties); each item centred
// and scaled by max(w / item.w, h / item.h); implicit size a square of the
// larger min side of item and replaced item; first wallpaper without a
// fade; a replacement fades 0 -> 1 over the old one, InOutQuad, 800 ms; a
// removal fades the old one 1 -> 0 (and holds `animating` for the 1000 ms
// pause); no transition while transitionsEnabled is false.
import QtQuick
import QtTest
import Sailfish.Silica.Background 1.0 as Background

Item {
    id: root
    width: 120
    height: 160

    Component {
        id: squareComponent
        Rectangle {
            property url imageUrl
            property string wallpaperFilter
            width: 10
            height: 10
            color: "green"
        }
    }
    Component {
        id: wideComponent
        Rectangle {
            property url imageUrl
            property string wallpaperFilter
            width: 40
            height: 20
            color: "blue"
        }
    }
    Component {
        id: loaderComponent
        Background.WallpaperLoader {
            anchors.fill: parent
        }
    }

    TestCase {
        name: "WallpaperLoader"
        when: windowShown

        function settle(loader) {
            wait(0)   // the coalesced reload
        }

        function test_placement_and_properties() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.properties = { "imageUrl": "file:///a.png", "wallpaperFilter": "glassBlur" }
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            compare(loader.item.imageUrl.toString(), "file:///a.png")
            compare(loader.item.wallpaperFilter, "glassBlur")
            // Centred.
            compare(loader.item.x, 55)
            compare(loader.item.y, 75)
            // Covers: max(120 / 10, 160 / 10) = 16.
            compare(loader.item.scale, 16)
            compare(loader.item.transformOrigin, Item.Center)
            // A square of min(w, h).
            compare(loader.implicitWidth, 10)
            compare(loader.implicitHeight, 10)
            // First wallpaper: no fade.
            compare(loader.item.opacity, 1)
            verify(!loader.animating)
            compare(loader.replacedItem, null)
        }

        function test_scale_takes_the_larger_ratio() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.wallpaper = wideComponent
            tryVerify(function() { return loader.item !== null })
            // max(120 / 40, 160 / 20) = 8; centred.
            compare(loader.item.scale, 8)
            compare(loader.item.x, 40)
            compare(loader.item.y, 70)
        }

        function test_replace_fades_in_over_the_old() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            var first = loader.item
            loader.wallpaper = wideComponent
            tryVerify(function() { return loader.item !== first })
            compare(loader.replacedItem, first)
            verify(loader.animating)
            compare(loader.fadeDuration, 800)
            // The larger min side of the two.
            compare(loader.implicitWidth, 20)
            // Mid-fade: between 0 and 1, the old one still fully shown.
            wait(400)
            verify(loader.item.opacity > 0.2 && loader.item.opacity < 0.8, "mid-fade " + loader.item.opacity)
            compare(first.opacity, 1)
            tryVerify(function() { return !loader.animating }, 2000)
            compare(loader.item.opacity, 1)
            compare(loader.replacedItem, null)
            compare(loader.implicitWidth, 20)
        }

        function test_fade_easing_is_in_out_quad() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            loader.wallpaper = wideComponent
            tryVerify(function() { return loader.animating })
            // InOutQuad: slow start (at 100 of 800 ms, t = 0.125 -> 0.031).
            wait(100)
            verify(loader.item.opacity < 0.12, "slow start " + loader.item.opacity)
        }

        function test_properties_change_reloads() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.properties = { "imageUrl": "file:///a.png", "wallpaperFilter": "" }
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            var first = loader.item
            // The same values again: no reload.
            loader.properties = { "imageUrl": "file:///a.png", "wallpaperFilter": "" }
            settle(loader)
            compare(loader.item, first)
            loader.properties = { "imageUrl": "file:///b.png", "wallpaperFilter": "" }
            tryVerify(function() { return loader.item !== first })
            compare(loader.item.imageUrl.toString(), "file:///b.png")
        }

        function test_removal_fades_out_with_pause() {
            var loader = createTemporaryObject(loaderComponent, root)
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            var first = loader.item
            loader.wallpaper = undefined
            tryVerify(function() { return loader.item === null })
            compare(loader.replacedItem, first)
            verify(loader.animating)
            wait(900)
            compare(first.opacity, 0)
            // The 1000 ms pause still runs.
            verify(loader.animating)
            tryVerify(function() { return !loader.animating }, 1000)
            compare(loader.replacedItem, null)
        }

        function test_no_transition_when_disabled() {
            var loader = createTemporaryObject(loaderComponent, root, { "transitionsEnabled": false })
            loader.wallpaper = squareComponent
            tryVerify(function() { return loader.item !== null })
            var first = loader.item
            loader.wallpaper = wideComponent
            tryVerify(function() { return loader.item !== first })
            verify(!loader.animating)
            compare(loader.replacedItem, null)
            compare(loader.item.opacity, 1)
        }
    }
}
