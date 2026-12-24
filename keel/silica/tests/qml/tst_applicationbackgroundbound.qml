// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ApplicationBackground's wallpaper window from a component of a QML file
// with `pragma ComponentBehavior: Bound`, as Keel's ApplicationWindow.qml
// is (design/silica-spec/6-background-gpu.adoc section 9: on complete, or
// when wallpaper becomes defined, with _windowComponent set, the component
// is instantiated, must be a WallpaperWindow, gets parentWindow, at most
// once). Qt 6 instantiates a bound component only in its creation context:
// the window must still be made, and see the ids of its file.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 120
    height: 160

    readonly property int side: 30

    Component {
        id: someComponent
        Item { }
    }

    Component {
        id: wallpaperWindowComponent
        Private.WallpaperWindow {
            windowVisible: true
            // An id of this file, as Silica's component reads `window`.
            windowWidth: root.side
            windowHeight: root.side
        }
    }

    Component {
        id: backgroundComponent
        Item {
            property alias background: bg
            ApplicationBackground {
                id: bg
            }
        }
    }

    // Set at creation: the window is made on component complete.
    Component {
        id: presetComponent
        Item {
            property alias background: presetBg
            ApplicationBackground {
                id: presetBg
                _windowComponent: wallpaperWindowComponent
                wallpaper: someComponent
            }
        }
    }

    TestCase {
        name: "ApplicationBackgroundBound"
        when: windowShown

        function test_made_when_wallpaper_set() {
            var holder = createTemporaryObject(backgroundComponent, root)
            var bg = holder.background
            bg._windowComponent = wallpaperWindowComponent
            compare(bg._wallpaperWindow(), null)
            bg.wallpaper = someComponent
            var w = bg._wallpaperWindow()
            verify(w, "made from a bound component")
            compare(w.parentWindow, root.Window.window)
            compare(w.windowWidth, 30)
            tryVerify(function() { return w.visible })
            compare(w.width, 30)
            bg.wallpaper = undefined
            bg.wallpaper = someComponent
            compare(bg._wallpaperWindow(), w, "at most once")
        }

        function test_made_on_complete() {
            var holder = createTemporaryObject(presetComponent, root)
            var w = holder.background._wallpaperWindow()
            verify(w, "made on complete from a bound component")
            compare(w.parentWindow, root.Window.window)
            compare(w.windowHeight, 30)
        }

        // The same component works again (no creation left pending).
        function test_component_still_usable() {
            var holder = createTemporaryObject(backgroundComponent, root)
            holder.background._windowComponent = wallpaperWindowComponent
            holder.background.wallpaper = someComponent
            verify(holder.background._wallpaperWindow())
            var direct = wallpaperWindowComponent.createObject(null)
            verify(direct, "the component still creates in its own context")
            direct.destroy()
        }
    }
}
