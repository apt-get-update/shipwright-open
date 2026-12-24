// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperLoader (Sailfish.Silica.Background), an AnimatedLoader, against
// design/silica-spec/6-background-gpu.adoc section 9 (B17 Q7 "Placement and
// cross-fade", the phone path points 6 and 7) and 1-page-stack.adoc
// "AnimatedLoader": reload on `wallpaper` or `properties` change through
// load() (one polish for both), asynchronous loads swapped in on Ready;
// each item centred and scaled by max(w / item.w, h / item.h); implicit
// size a square of the larger min side of item and replaced item;
// `animate` handled by the owner as the BSD WallpaperWindow component does
// (first wallpaper: raise, no fade; removal: lower + 1000 ms pause, no fade
// in the loader; replace: animateOpacity(), the new item fades 0 -> 1 over
// the old one, FadeAnimation InOutQuad 800 ms); completeAnimation completes
// the fade; no `animate` while transitionEnabled is false.
//
// The loaders are made from text (owner()), so on a build without these
// names each test fails on its own instead of the whole file.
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
        id: tallComponent
        Rectangle {
            property url imageUrl
            property string wallpaperFilter
            width: 20
            height: 40
            color: "red"
        }
    }

    TestCase {
        id: test
        name: "WallpaperLoader"
        when: windowShown

        property var made: []

        // The owner as the BSD WallpaperWindow component (ApplicationWindow
        // 1.2.156, wallpaperWindowComponent), counting raise() / lower();
        // `alwaysFade` makes it call animateOpacity() on every animate.
        readonly property string ownerText:
            "import QtQuick\n"
            + "import Sailfish.Silica.Background 1.0 as Background\n"
            + "Background.WallpaperLoader {\n"
            + "    id: l\n"
            + "    property int raises: 0\n"
            + "    property int lowers: 0\n"
            + "    property int animates: 0\n"
            + "    property int created: 0\n"
            + "    property int animatingFalls: 0\n"
            + "    property var lastCreated: null\n"
            + "    property bool alwaysFade: false\n"
            + "    readonly property bool pauseRunning: lowerAnimation.running\n"
            + "    transitionEnabled: true\n"
            + "    animating: opacityAnimationRunning || lowerAnimation.running\n"
            + "    onAnimatingChanged: if (!animating) animatingFalls++\n"
            + "    onAnimate: {\n"
            + "        animates++\n"
            + "        if (alwaysFade) { animateOpacity(); return }\n"
            + "        if (!replacedItem) { raises++ }\n"
            + "        else if (!item) { lowers++; lowerAnimation.restart() }\n"
            + "        else { animateOpacity() }\n"
            + "    }\n"
            + "    onCompleteAnimation: { completeOpacityAnimation(); lowerAnimation.complete() }\n"
            + "    onInitializeItem: function(i) { created++; lastCreated = i }\n"
            + "    PauseAnimation { id: lowerAnimation; duration: 1000; running: false }\n"
            + "}\n"

        function owner(anchored) {
            var l = Qt.createQmlObject(ownerText, root)
            made.push(l)
            if (anchored !== false)
                l.anchors.fill = root
            return l
        }

        function cleanup() {
            for (var i = 0; i < made.length; ++i) {
                if (made[i])
                    made[i].destroy()
            }
            made = []
            wait(0)
        }

        function findAnimation(loader) {
            for (var i = 0; i < loader.data.length; ++i) {
                if (loader.data[i].objectName === "keelWallpaperOpacityAnimation")
                    return loader.data[i]
            }
            return null
        }

        // Native names: an AnimatedLoader (load, status, asynchronous,
        // transitionEnabled, a writable animating, item, replacedItem, the
        // animate / completeAnimation signals) plus animateOpacity(),
        // completeOpacityAnimation() and opacityAnimationRunning.
        function test_native_names() {
            var l = owner()
            compare(typeof l.load, "function")
            compare(typeof l.animateOpacity, "function")
            compare(typeof l.completeOpacityAnimation, "function")
            compare(l.status, 0)                 // AnimatedLoader.Null
            compare(l.asynchronous, false)
            compare(l.transitionEnabled, true)
            compare(l.opacityAnimationRunning, false)
            compare(l.animating, false)
            compare(l.item, null)
            compare(l.replacedItem, null)
            compare(l.wallpaper, undefined)
            verify(l.properties !== undefined)
            verify(l.transitionsEnabled === undefined, "the stand-in's name is gone")
        }

        // The fade: a FadeAnimation of opacity, InOutQuad, 800 ms.
        function test_fade_animation_values() {
            var l = owner()
            var fade = findAnimation(l)
            verify(fade, "the opacity animation")
            compare(fade.property, "opacity")
            compare(fade.duration, 800)
            compare(fade.easing.type, Easing.InOutQuad)
        }

        function test_first_wallpaper_raises_without_fade() {
            var l = owner()
            l.properties = { "imageUrl": "file:///a.png", "wallpaperFilter": "glassBlur" }
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            compare(l.item.imageUrl.toString(), "file:///a.png")
            compare(l.item.wallpaperFilter, "glassBlur")
            compare(l.status, 1)                 // Ready
            // animate with no replaced item: the owner raises, no fade.
            compare(l.animates, 1)
            compare(l.raises, 1)
            compare(l.replacedItem, null)
            compare(l.item.opacity, 1)
            verify(!l.opacityAnimationRunning)
            verify(!l.animating)
            // Centred.
            compare(l.item.x, 55)
            compare(l.item.y, 75)
            // Covers: max(120 / 10, 160 / 10) = 16.
            compare(l.item.scale, 16)
            compare(l.item.transformOrigin, Item.Center)
            // A square of min(w, h).
            compare(l.implicitWidth, 10)
            compare(l.implicitHeight, 10)
        }

        function test_scale_takes_the_larger_ratio() {
            var l = owner()
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== null })
            // max(120 / 40, 160 / 20) = 8; centred.
            compare(l.item.scale, 8)
            compare(l.item.x, 40)
            compare(l.item.y, 70)
        }

        function test_replace_fades_in_over_the_old() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== first })
            compare(l.replacedItem, first)
            compare(l.raises, 1)
            compare(l.lowers, 0)
            verify(l.opacityAnimationRunning)
            verify(l.animating)
            verify(l.item.opacity < 0.2, "starts from 0: " + l.item.opacity)
            // The larger min side of the two.
            compare(l.implicitWidth, 20)
            // Mid-fade: between 0 and 1, the old one still fully shown.
            wait(400)
            verify(l.item.opacity > 0.2 && l.item.opacity < 0.8, "mid-fade " + l.item.opacity)
            compare(first.opacity, 1)
            tryVerify(function() { return !l.animating }, 2000)
            verify(!l.opacityAnimationRunning)
            compare(l.item.opacity, 1)
            compare(l.replacedItem, null)
            compare(l.implicitWidth, 20)
        }

        // opacityAnimationRunning follows the fade (B19: the owner binds
        // animating to it): true from animateOpacity() until the 800 ms
        // end, false again after; the replaced item goes only then.
        function test_opacity_animation_running() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            verify(!l.opacityAnimationRunning)
            var first = l.item
            l.wallpaper = tallComponent
            tryVerify(function() { return l.item !== first })
            verify(l.opacityAnimationRunning)
            wait(600)
            verify(l.opacityAnimationRunning, "still running at 600 ms")
            compare(l.replacedItem, first)
            tryVerify(function() { return !l.opacityAnimationRunning }, 1000)
            compare(l.replacedItem, null)
            verify(!l.animating)
        }

        function test_fade_easing_is_in_out_quad() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            l.wallpaper = wideComponent
            tryVerify(function() { return l.animating })
            // InOutQuad: slow start (at 100 of 800 ms, t = 0.125 -> 0.031).
            wait(100)
            verify(l.item.opacity < 0.12, "slow start " + l.item.opacity)
        }

        // Every properties change loads again with the new values (load()
        // with the properties); a wallpaper and a properties change in one
        // turn make one item (one polish).
        function test_properties_change_reloads() {
            var l = owner()
            l.properties = { "imageUrl": "file:///a.png", "wallpaperFilter": "" }
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            compare(l.created, 1)
            var first = l.item
            l.properties = { "imageUrl": "file:///b.png", "wallpaperFilter": "" }
            tryVerify(function() { return l.item !== first })
            compare(l.created, 2)
            compare(l.item.imageUrl.toString(), "file:///b.png")
            var second = l.item
            l.wallpaper = wideComponent
            l.properties = { "imageUrl": "file:///c.png", "wallpaperFilter": "blur" }
            tryVerify(function() { return l.item !== second })
            wait(50)
            compare(l.created, 3)
            compare(l.item.width, 40)
            compare(l.item.imageUrl.toString(), "file:///c.png")
            compare(l.item.wallpaperFilter, "blur")
        }

        // Removal: animate with no new item; the owner lowers its window
        // and pauses 1000 ms. The loader fades nothing out itself.
        function test_removal_lowers_without_fade() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = undefined
            tryVerify(function() { return l.item === null })
            compare(l.replacedItem, first)
            compare(l.lowers, 1)
            compare(l.status, 0)                 // Null
            verify(l.animating)
            verify(!l.opacityAnimationRunning)
            wait(900)
            // Not faded inside the loader; the pause still runs.
            compare(first.opacity, 1)
            verify(l.animating)
            tryVerify(function() { return !l.animating }, 1000)
            compare(l.replacedItem, null)
        }

        // animateOpacity() with only a replaced item fades it 1 -> 0.
        function test_animate_opacity_replaced_only() {
            var l = owner()
            l.alwaysFade = true
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            // Here the first wallpaper fades in too (no replaced item).
            tryVerify(function() { return !l.animating }, 2000)
            compare(first.opacity, 1)
            l.wallpaper = undefined
            tryVerify(function() { return l.item === null })
            compare(l.replacedItem, first)
            verify(l.opacityAnimationRunning)
            wait(400)
            verify(first.opacity > 0.2 && first.opacity < 0.8, "fading out " + first.opacity)
            tryVerify(function() { return !l.animating }, 2000)
            compare(l.replacedItem, null)
        }

        // completeAnimation (transitionEnabled turned false while animating)
        // completes the fade at once: the new item at 1, the old one gone.
        function test_complete_animation_completes_the_fade() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== first })
            verify(l.animating)
            wait(100)
            l.transitionEnabled = false
            verify(!l.opacityAnimationRunning)
            verify(!l.animating)
            compare(l.item.opacity, 1)
            compare(l.replacedItem, null)
        }

        function test_complete_animation_completes_the_pause() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            l.wallpaper = undefined
            tryVerify(function() { return l.item === null })
            verify(l.pauseRunning)
            l.transitionEnabled = false
            verify(!l.pauseRunning)
            verify(!l.animating)
            compare(l.replacedItem, null)
        }

        function test_no_transition_when_disabled() {
            var l = owner()
            l.transitionEnabled = false
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== first })
            compare(l.animates, 0)
            verify(!l.animating)
            compare(l.replacedItem, null)
            compare(l.item.opacity, 1)
        }

        // A replacement during a cross-fade: the item that was fading in
        // becomes the replaced one and stays (animating does not drop), the
        // new one fades in over it.
        function test_replace_during_fade_keeps_the_fading_item() {
            var l = owner()
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== first })
            var second = l.item
            wait(200)
            verify(l.animating)
            var falls = l.animatingFalls
            l.wallpaper = tallComponent
            tryVerify(function() { return l.item !== second })
            compare(l.replacedItem, second)
            compare(l.animatingFalls, falls, "animating stayed true")
            verify(l.opacityAnimationRunning)
            verify(l.item.opacity < 0.2, "the new one starts from 0: " + l.item.opacity)
            // Keel: the fade that was running is completed, so the item
            // under the new one is fully drawn.
            compare(second.opacity, 1)
            tryVerify(function() { return !l.animating }, 2000)
            compare(l.replacedItem, null)
            compare(l.item.opacity, 1)
        }

        // Asynchronous: the item gets the loader's asynchronous in its
        // attached object and is swapped in only when it reports Ready; the
        // old one stays meanwhile.
        function test_asynchronous_swap_on_ready() {
            var waiting = Qt.createComponent("data/WallpaperWaiting.qml")
            compare(waiting.status, Component.Ready, waiting.errorString())
            var l = owner()
            l.asynchronous = true
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            var first = l.item
            l.wallpaper = waiting
            tryVerify(function() { return l.created === 2 && l.lastCreated !== null })
            var next = l.lastCreated
            compare(next.loaderAsynchronous, true)
            wait(50)
            compare(l.item, first)
            compare(l.status, 2)                 // Loading
            compare(l.animates, 1)
            next.ready = true
            tryVerify(function() { return l.item === next })
            compare(l.status, 1)
            compare(l.replacedItem, first)
            verify(l.opacityAnimationRunning)
            tryVerify(function() { return !l.animating }, 2000)
            compare(l.replacedItem, null)
        }

        // The phone path: an unanchored loader has its implicit square size,
        // so one item has scale 1 and, during a cross-fade between two sizes,
        // the smaller one is scaled up to the larger square.
        function test_unanchored_square() {
            var l = owner(false)
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== null })
            compare(l.width, 10)
            compare(l.height, 10)
            compare(l.item.scale, 1)
            compare(l.item.x, 0)
            var first = l.item
            l.wallpaper = wideComponent
            tryVerify(function() { return l.item !== first })
            compare(l.width, 20)
            compare(l.height, 20)
            compare(first.scale, 2)              // 10 x 10 up to 20 x 20
            compare(l.item.scale, 1)             // max(20 / 40, 20 / 20)
            compare(l.item.x, -10)
            tryVerify(function() { return !l.animating }, 2000)
            compare(l.width, 20)
            var second = l.item
            l.wallpaper = squareComponent
            tryVerify(function() { return l.item !== second })
            compare(l.width, 20)                 // max(10, 20) while both exist
            compare(l.item.scale, 2)
            tryVerify(function() { return !l.animating }, 2000)
            compare(l.width, 10)
            compare(l.item.scale, 1)
        }
    }
}
