// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode (a phone, Shell.phone): the app's own wallpaper
// (background.image) is a WallpaperWindow under the app window, as in
// Silica (design/silica-spec/6-background-gpu.adoc section 9, "the phone
// path"): ApplicationWindow sets background._windowComponent; one window,
// made the first time an image is set and kept; its transient parent is
// the app window; it is the square of its WallpaperLoader and shown while
// the loader has an item or a replaced item; the first picture raises it,
// not faded inside the window (Lipstick's 800 ms fade from the ambience is
// Lipstick's), a new one cross-fades in over the old (800 ms, InOutQuad),
// and when the picture goes it is lowered, held 1000 ms with the old
// picture unfaded (Lipstick's fade back keeps its source), then hidden.
// The in-app wallpaper draws nothing, nor does the app window draw
// background.color (it only goes to Lipstick, BACKGROUND_ATTRIBUTES); the
// window gets no colour, flags or Lipstick app-window properties of its
// own. raise() / lower() are counted by ApplicationWindow (_keelRaised,
// _keelLowered): what Lipstick does with them is phone-only.
import QtQuick
import QtQuick.Window
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectAppWallpaper"
    when: windowShown
    width: 200
    height: 300

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    readonly property url wide: Qt.resolvedUrl("../qml/data/square-wide.png")
    readonly property url tall: Qt.resolvedUrl("../qml/data/square-tall.png")

    function findChild(item, objectName) {
        if (!item)
            return null
        if (item.objectName === objectName)
            return item
        for (var i = 0; i < item.children.length; ++i) {
            var found = findChild(item.children[i], objectName)
            if (found)
                return found
        }
        return null
    }

    function wallpaperWindow() {
        return app.background._wallpaperWindow()
    }

    function wallpaperLoader() {
        var w = wallpaperWindow()
        return w ? findChild(w.contentItem, "keelWallpaperLoader") : null
    }

    function initTestCase() {
        verify(Shell.phone, "direct mode is the phone path")
        tryVerify(function() { return Shell.lipstickProperty(test.Window.window, "WINID") > 0 })
        // The plain ImageWallpaper (no filter).
        app.background.filter = ""
    }

    function cleanupTestCase() {
        app.background.color = undefined
        app.background.image = ""
        app.background.filter = undefined
    }

    function test_1_no_window_without_an_image() {
        verify(app.background._windowComponent !== null, "the phone path sets _windowComponent")
        compare(app.background.wallpaper, undefined)
        compare(wallpaperWindow(), null)
    }

    function test_2_first_picture_raises_without_fade() {
        app.background.image = test.wide
        var w = wallpaperWindow()
        verify(w, "made when the image is set")
        compare(w.objectName, "keelWallpaperWindow")
        // A transient of the app window.
        compare(w.parentWindow, test.Window.window)
        compare(w.transientParent, test.Window.window)

        var loader = wallpaperLoader()
        verify(loader, "the WallpaperLoader inside it")
        tryVerify(function() { return loader.item !== null }, 3000)
        compare(loader.item.imageUrl, app.background.image)
        compare(loader.item.wallpaperFilter, "")
        // Shown once the loader has its item; raised, not faded.
        tryVerify(function() { return w.visible }, 3000)
        compare(w.windowVisible, true)
        compare(w._keelRaised, 1)
        compare(w._keelLowered, 0)
        compare(loader.item.opacity, 1)
        verify(!loader.animating)
        compare(loader.replacedItem, null)
        // The loader's square: the silica-square crop of 30 x 10 is 10 x 10.
        tryCompare(w, "width", 10)
        compare(w.height, 10)
        compare(w.windowWidth, loader.width)
        compare(w.windowHeight, loader.height)

        // Nothing of its own: default colour and flags, no app-window
        // properties for Lipstick (it is no app window).
        verify(Qt.colorEqual(w.color, "white"), "default clear colour " + w.color)
        compare(w.flags, Qt.Window)
        compare(Shell.lipstickProperty(w, "WINID"), undefined)
        compare(Shell.lipstickProperty(w, "BACKGROUND_VISIBLE"), undefined)
        compare(Shell.lipstickProperty(w, "BACKGROUND_ATTRIBUTES"), undefined)

        // The in-app wallpaper draws nothing on the phone.
        var inApp = findChild(app, "keelAppWallpaper")
        verify(inApp)
        compare(inApp.wallpaper, undefined)
        compare(inApp.item, null)
        verify(!inApp.parent.visible)
    }

    function test_3_replace_cross_fades() {
        var w = wallpaperWindow()
        var loader = wallpaperLoader()
        var first = loader.item
        verify(first)
        app.background.image = test.tall
        compare(wallpaperWindow(), w, "one window")
        tryVerify(function() { return loader.item !== null && loader.item !== first }, 3000)
        compare(loader.replacedItem, first)
        verify(loader.animating)
        // InOutQuad: slow start (at about 100 of 800 ms, well under 0.12).
        wait(100)
        verify(loader.item.opacity < 0.12, "slow start " + loader.item.opacity)
        // Mid-fade the new one is half in, the old one fully shown under it.
        wait(300)
        verify(loader.item.opacity > 0.2 && loader.item.opacity < 0.8, "mid-fade " + loader.item.opacity)
        compare(first.opacity, 1)
        verify(w.visible)
        tryVerify(function() { return !loader.animating }, 2000)
        compare(loader.replacedItem, null)
        compare(loader.item.opacity, 1)
        // A replace neither raises nor lowers the window.
        compare(w._keelRaised, 1)
        compare(w._keelLowered, 0)
        verify(w.visible)
    }

    function test_4_removal_lowers_and_holds_1000ms() {
        var w = wallpaperWindow()
        var loader = wallpaperLoader()
        var shown = loader.item
        verify(shown)
        app.background.image = ""
        compare(app.background.wallpaper, undefined)
        tryVerify(function() { return loader.item === null })
        compare(w._keelLowered, 1)
        compare(loader.replacedItem, shown)
        verify(loader.animating, "the 1000 ms pause")
        // Held: the old picture stays, not faded, the window still shown.
        wait(700)
        compare(shown.opacity, 1)
        verify(loader.animating)
        compare(w.windowVisible, true)
        verify(w.visible)
        // Then the replaced item goes and the window is hidden.
        tryVerify(function() { return !loader.animating }, 1000)
        compare(loader.replacedItem, null)
        compare(w.windowVisible, false)
        tryVerify(function() { return !w.visible })
        // Kept, never destroyed.
        compare(wallpaperWindow(), w)
        compare(w._keelRaised, 1)
    }

    function test_5_again_the_same_window() {
        var w = wallpaperWindow()
        app.background.image = test.wide
        compare(wallpaperWindow(), w, "at most one window")
        var loader = wallpaperLoader()
        tryVerify(function() { return loader.item !== null }, 3000)
        tryVerify(function() { return w.visible }, 3000)
        compare(w._keelRaised, 2)
        compare(w._keelLowered, 1)
        compare(loader.item.opacity, 1)
        compare(findChild(app, "keelAppWallpaper").item, null)
    }

    // A visible Rectangle-like item (one with a border group) that fills
    // with colour `c`, inside a visible subtree of `item`, or null.
    function filledWith(item, c) {
        if (!item || !item.visible || item.opacity === 0)
            return null
        if (item.border !== undefined && typeof item.color === "object" && item.width > 0
                && item.height > 0 && Qt.colorEqual(item.color, c))
            return item
        for (var i = 0; i < item.children.length; ++i) {
            var found = filledWith(item.children[i], c)
            if (found)
                return found
        }
        return null
    }

    // Lipstick draws background.color over the wallpaper (it gets it in
    // BACKGROUND_ATTRIBUTES); the app window draws nothing of it, or the
    // picture is tinted twice.
    function test_6_background_color_not_drawn_in_app() {
        var colour = "#80200000"
        var before = grabImage(app)
        app.background.color = colour
        verify(app._explicitBackgroundColor)
        tryVerify(function() {
            var p = Shell.lipstickProperty(test.Window.window, "BACKGROUND_ATTRIBUTES")
            return p !== undefined && JSON.parse(p).color === "#80200000"
        })
        compare(filledWith(app, colour), null, "no in-app colour rectangle")
        var after = grabImage(app)
        var x = Math.floor(app.width / 2), y = Math.floor(app.height / 2)
        compare(after.alpha(x, y), before.alpha(x, y), "nothing drawn at the centre")
        verify(after.equals(before), "the app draws the same with background.color set")
        app.background.color = undefined
    }
}
