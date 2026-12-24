// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode and the app's WallpaperWindow (plugin/cpp/shellclient.cpp):
// it has the app window as transient parent and is no app window for
// Lipstick, so ApplicationWindow.activate() (Shell.activate()) raises and
// activates the app window, never the wallpaper window; and it gets no
// content orientation (Lipstick turns it with the app window).
import QtQuick
import QtQuick.Window
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

TestCase {
    id: test
    name: "DirectWallpaperWindow"
    when: windowShown
    width: 100
    height: 100

    Component {
        id: wallpaperComponent
        Private.WallpaperWindow {
            windowVisible: true
            windowWidth: 30
            windowHeight: 30
        }
    }

    Component {
        id: appComponent
        Window {
            transientParent: null
            width: 50
            height: 50
            visible: true
        }
    }

    function cleanup() {
        test.Window.window.visible = true
    }

    // The wallpaper window made first, so it comes before the app window
    // among the top-level windows.
    function wallpaperUnder() {
        var wallpaper = createTemporaryObject(wallpaperComponent, null)
        var appWindow = createTemporaryObject(appComponent, null)
        verify(wallpaper)
        verify(appWindow)
        tryVerify(function() { return appWindow.visible })
        compare(appWindow.transientParent, null)
        wallpaper.parentWindow = appWindow
        tryVerify(function() { return wallpaper.visible })
        compare(wallpaper.transientParent, appWindow)
        return { wallpaper: wallpaper, appWindow: appWindow }
    }

    function test_activateSkipsTheWallpaperWindow() {
        var w = wallpaperUnder()
        // Only these two are visible top-level windows now.
        test.Window.window.visible = false
        // Shown last: the offscreen platform focused it.
        tryVerify(function() { return w.wallpaper.active })
        verify(!w.appWindow.active)
        Shell.activate()
        tryCompare(w.appWindow, "active", true)
        compare(w.wallpaper.active, false)
    }

    function test_noContentOrientationOnTheWallpaperWindow() {
        var w = wallpaperUnder()
        compare(w.wallpaper.contentOrientation, Qt.PrimaryOrientation)
        Shell.setContentOrientation(90)
        compare(w.appWindow.contentOrientation, Qt.LandscapeOrientation)
        compare(w.wallpaper.contentOrientation, Qt.PrimaryOrientation)
        Shell.setContentOrientation(0)
        compare(w.appWindow.contentOrientation, Qt.PortraitOrientation)
        compare(w.wallpaper.contentOrientation, Qt.PrimaryOrientation)
    }
}
