// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ImageWallpaper and ThemeImageWallpaper report their picture's status to
// the AnimatedLoader that made them and load as it does, against
// design/silica-spec/6-background-gpu.adoc section 9, B17 Q7: `asynchronous`
// = the loader's attached `asynchronous`; status -> attached
// AnimatedLoader.status (Loading -> Loading, Ready -> Ready, Null / Error ->
// Error; ThemeImageWallpaper the same, with no sourceItem). So an
// asynchronous loader swaps the wallpaper in only once its picture is
// ready (phone path point 7: "the item swap waits for the new item's
// status"), and a picture that fails fails the load.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0
import Sailfish.Silica.Background 1.0 as Background

Item {
    id: root
    width: 100
    height: 100

    Component {
        id: plainComponent
        Background.ImageWallpaper {}
    }
    Component {
        id: themeComponent
        Background.ThemeImageWallpaper {}
    }
    Component {
        id: loaderComponent
        AnimatedLoader {
            property int statusAtSwap: -1
            property bool readyAtSwap: false
            property int errors: 0
            anchors.fill: parent
            transitionEnabled: false
            onItemChanged: {
                if (item) {
                    statusAtSwap = item.wallpaperStatus
                    readyAtSwap = item.ready
                }
            }
            onError: errors++
        }
    }

    TestCase {
        name: "WallpaperStatus"
        when: windowShown

        function picture() {
            return Qt.resolvedUrl("data/square-wide.png")
        }

        function test_image_wallpaper_swapped_in_when_ready() {
            var l = createTemporaryObject(loaderComponent, root, { "asynchronous": true })
            l.load(plainComponent, "", { "imageUrl": picture() })
            tryVerify(function() { return l.item !== null }, 5000)
            compare(l.statusAtSwap, Image.Ready)
            // Asynchronous, the picture turns Ready after the item exists
            // and the swap runs inside that change: `ready` must already
            // agree with the status then (it failed while the loader's
            // status was bound next to `ready` instead of from it).
            verify(l.readyAtSwap)
            compare(l.status, AnimatedLoader.Ready)
            // The loader's asynchronous.
            compare(l.item.asynchronous, true)
        }

        function test_image_wallpaper_synchronous_with_the_loader() {
            var l = createTemporaryObject(loaderComponent, root, { "asynchronous": false })
            l.load(plainComponent, "", { "imageUrl": picture() })
            tryVerify(function() { return l.item !== null }, 5000)
            compare(l.item.asynchronous, false)
            compare(l.statusAtSwap, Image.Ready)
        }

        function test_image_wallpaper_error_fails_the_load() {
            var l = createTemporaryObject(loaderComponent, root, { "asynchronous": true })
            l.load(plainComponent, "", { "imageUrl": "file:///nonexistent/keel-wallpaper.png" })
            tryCompare(l, "status", AnimatedLoader.Error, 5000)
            verify(l.errors > 0)
            compare(l.item, null)
        }

        function test_theme_wallpaper_swapped_in_when_ready() {
            var l = createTemporaryObject(loaderComponent, root, { "asynchronous": true })
            l.load(themeComponent, "", { "imageUrl": picture(), "wallpaperFilter": "" })
            tryVerify(function() { return l.item !== null }, 5000)
            compare(l.statusAtSwap, Image.Ready)
            verify(l.readyAtSwap)
            compare(l.item._asynchronous, true)
        }
    }
}
