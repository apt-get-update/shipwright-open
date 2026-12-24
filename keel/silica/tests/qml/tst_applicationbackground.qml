// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ApplicationBackground (ApplicationWindow.background) and the app's own
// wallpaper, against design/silica-spec/6-background-gpu.adoc section 9
// (B15 answer) and 0-api-reference.adoc: the type and its API (wallpaper a
// JS value, default undefined; filter and material strings following Theme,
// "glassBlur" / "glass" when Theme has none, until written; one change
// signal each plus patternChanged), the wallpaper window made from
// _windowComponent (complete, wallpaper not undefined, a WallpaperWindow,
// parentWindow = the app's window, at most once), Silica's BSD wallpaper
// rule (none without an image, ImageWallpaper when filter is "", else
// ThemeImageWallpaper), and the wallpaper Keel draws from it when no
// compositor does.
import QtQuick
import QtQuick.Window
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 120
    height: 160

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    ApplicationBackground {
        id: standalone
    }

    Component {
        id: someComponent
        Item { }
    }

    Component {
        id: wallpaperWindowComponent
        Private.WallpaperWindow {
            windowVisible: true
            windowWidth: 30
            windowHeight: 20
        }
    }

    Component {
        id: notAWindowComponent
        Item { }
    }

    Window {
        id: otherWindow
        width: 40
        height: 40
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

    SignalSpy { id: wallpaperSpy; target: standalone; signalName: "wallpaperChanged" }
    SignalSpy { id: imageSpy; target: standalone; signalName: "imageChanged" }
    SignalSpy { id: filterSpy; target: standalone; signalName: "filterChanged" }
    SignalSpy { id: windowComponentSpy; target: standalone; signalName: "windowComponentChanged" }

    TestCase {
        id: test
        name: "ApplicationBackground"
        when: windowShown

        function cleanup() {
            app.background.image = ""
            app.background.filter = undefined
        }

        function test_api_and_defaults() {
            verify(app.background instanceof ApplicationBackground)
            compare(standalone.wallpaper, undefined)
            compare(standalone._windowComponent, null)
            compare(standalone.image.toString(), "")
            // Theme._wallpaperFilter and _backgroundMaterial are empty here.
            compare(Theme._wallpaperFilter, "")
            compare(standalone.filter, "glassBlur")
            compare(standalone.material, "glass")
            compare(typeof standalone.patternChanged, "function")
            compare(typeof standalone.materialChanged, "function")
            compare(typeof standalone.colorChanged, "function")
            compare(standalone._wallpaperWindow(), null)
        }

        function test_properties_and_signals() {
            wallpaperSpy.clear()
            standalone.wallpaper = someComponent
            compare(standalone.wallpaper, someComponent)
            compare(wallpaperSpy.count, 1)
            standalone.wallpaper = someComponent
            compare(wallpaperSpy.count, 1)
            standalone.wallpaper = undefined
            compare(standalone.wallpaper, undefined)
            compare(wallpaperSpy.count, 2)

            windowComponentSpy.clear()
            standalone._windowComponent = someComponent
            compare(standalone._windowComponent, someComponent)
            standalone._windowComponent = undefined
            compare(standalone._windowComponent, null)
            compare(windowComponentSpy.count, 2)

            imageSpy.clear()
            standalone.image = Qt.resolvedUrl("data/square-wide.png")
            standalone.image = Qt.resolvedUrl("data/square-wide.png")
            compare(imageSpy.count, 1)

            // Written: no longer follows; reset: follows again.
            filterSpy.clear()
            standalone.filter = ""
            compare(standalone.filter, "")
            compare(filterSpy.count, 1)
            standalone.filter = "blur"
            compare(filterSpy.count, 2)
            standalone.filter = undefined
            compare(standalone.filter, "glassBlur")
            compare(filterSpy.count, 3)
        }

        function test_wallpaper_window_made_once() {
            var holder = createTemporaryObject(backgroundComponent, root)
            var bg = holder.background
            bg._windowComponent = wallpaperWindowComponent
            // wallpaper undefined: no window.
            compare(bg._wallpaperWindow(), null)
            bg.wallpaper = someComponent
            var w = bg._wallpaperWindow()
            verify(w, "made when wallpaper is set")
            compare(w.parentWindow, root.Window.window)
            compare(w.windowVisible, true)
            tryVerify(function() { return w.visible })
            compare(w.width, 30)
            bg.wallpaper = undefined
            bg.wallpaper = someComponent
            compare(bg._wallpaperWindow(), w, "at most once")
        }

        function test_parent_window_follows_scene_changes() {
            var holder = createTemporaryObject(backgroundComponent, root)
            var bg = holder.background
            bg._windowComponent = wallpaperWindowComponent
            bg.wallpaper = someComponent
            var w = bg._wallpaperWindow()
            verify(w)
            compare(w.parentWindow, root.Window.window)
            // Moved into another window: set again (B17 Q9).
            holder.parent = otherWindow.contentItem
            compare(w.parentWindow, otherWindow)
            // Out of any window: null.
            holder.parent = null
            compare(w.parentWindow, null)
            holder.parent = root
            compare(w.parentWindow, root.Window.window)
        }

        function test_not_a_wallpaper_window_is_deleted() {
            var holder = createTemporaryObject(backgroundComponent, root)
            var bg = holder.background
            bg.wallpaper = someComponent
            bg._windowComponent = notAWindowComponent
            compare(bg._wallpaperWindow(), null)
            bg._windowComponent = wallpaperWindowComponent
            compare(bg._wallpaperWindow(), null, "not retried")
        }

        function test_wallpaper_rule() {
            compare(app.background.wallpaper, undefined)
            app.background.image = Qt.resolvedUrl("data/background-stripes.png")
            // The default filter, "glassBlur": ThemeImageWallpaper.
            var themed = app.background.wallpaper
            verify(themed)
            app.background.filter = ""
            var plain = app.background.wallpaper
            verify(plain)
            verify(plain !== themed)
            app.background.filter = "blur"
            compare(app.background.wallpaper, themed)
            app.background.image = ""
            compare(app.background.wallpaper, undefined)
        }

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

        function test_app_wallpaper_drawn() {
            // Off the phone: no wallpaper window, Keel draws the app's
            // wallpaper in the app window.
            compare(app.background._windowComponent, null)
            var loader = findChild(app, "keelAppWallpaper")
            verify(loader)
            compare(loader.item, null)
            var ambience = findChild(app, "keelAmbienceWallpaper")
            verify(ambience)
            tryVerify(function() { return ambience.visible })

            app.background.filter = ""
            app.background.image = Qt.resolvedUrl("data/square-wide.png")
            tryVerify(function() { return loader.item !== null })
            compare(app.background._wallpaperWindow(), null, "no wallpaper window off the phone")
            compare(loader.item.imageUrl, app.background.image)
            compare(loader.item.wallpaperFilter, "")
            verify(loader.item.filtered === undefined, "ImageWallpaper")
            // The silica-square crop of the image (section 8).
            compare(loader.item.source.toString(),
                    "image://silica-square/" + encodeURIComponent(app.background.image.toString()))
            compare(loader.item.cache, false)
            tryVerify(function() { return loader.item.ready })
            // First wallpaper: no fade.
            compare(loader.item.opacity, 1)
            verify(!loader.animating)
            // The app's picture replaces the ambience's.
            verify(!ambience.visible)
            // Drawn plainly, no overlay colour: the 10 x 10 green square
            // centred and scaled to cover the 120 x 160 window.
            var grab = grabImage(root)
            for (var p of [[2, 2], [60, 80], [117, 157]])
                verify(grab.green(p[0], p[1]) > 200 && grab.red(p[0], p[1]) < 40 && grab.blue(p[0], p[1]) < 40,
                       "green, uncovered, at " + p)

            // A filter: ThemeImageWallpaper, cross-faded in over the plain one.
            var plainItem = loader.item
            app.background.filter = undefined
            tryVerify(function() { return loader.item !== plainItem })
            verify(loader.item.filtered !== undefined, "ThemeImageWallpaper")
            compare(loader.item.wallpaperFilter, "glassBlur")
            compare(loader.replacedItem, plainItem)
            verify(loader.animating)
            tryVerify(function() { return !loader.animating }, 3000)
            compare(loader.replacedItem, null)
            compare(loader.item.opacity, 1)
            tryVerify(function() { return loader.item.ready })
            // Filtered (filter types present) or not, a flat green picture
            // stays green.
            grab = grabImage(root)
            verify(grab.green(60, 80) > 150 && grab.red(60, 80) < 80, "still green")

            app.background.image = ""
            tryVerify(function() { return loader.item === null })
            // No window to lower off the phone: the picture fades out
            // (animateOpacity() with only the replaced item) and is held
            // for the 1000 ms Silica holds its window.
            var gone = loader.replacedItem
            verify(gone)
            verify(loader.animating)
            wait(850)
            compare(gone.opacity, 0)
            verify(loader.animating)
            tryVerify(function() { return ambience.visible })
            tryVerify(function() { return loader.replacedItem === null }, 3000)
            verify(!loader.animating)
        }

        function test_color_follows_theme() {
            compare(standalone._colorExplicit, false)
            compare(standalone.color, Theme._wallpaperOverlayColor)
            var spy = createTemporaryQmlObject("import QtTest; SignalSpy { signalName: \"colorChanged\" }", test)
            spy.target = standalone
            standalone.color = "#ff0000"
            compare(standalone._colorExplicit, true)
            compare(standalone.color, Qt.color("#ff0000"))
            compare(spy.count, 1)
            standalone.color = undefined
            compare(standalone._colorExplicit, false)
            compare(standalone.color, Theme._wallpaperOverlayColor)
            compare(spy.count, 2)
            // The followed colour is not the app's own: Keel's window keeps
            // drawing the ambience.
            compare(app._explicitBackgroundColor, false)
        }
    }
}
