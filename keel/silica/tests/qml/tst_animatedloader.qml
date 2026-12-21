// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader (Sailfish.Silica.private): active (false unloads),
// transitionEnabled (follows visible until written; false swaps at once but
// still ends the transition), transitioning, transitionComplete, the ready
// order (itemChanged, replacedItemChanged, animate, statusChanged, loaded),
// animate's argument (always ""), the first load not animated.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600

    Component {
        id: content
        Item { width: 10; height: 10 }
    }
    Component {
        id: other
        Item { width: 20; height: 20 }
    }

    Component {
        id: loaderComponent
        AnimatedLoader {
            id: loader
            property var animations: []
            property var events: []
            property bool transitioningInAnimate
            property bool runAnimation: true
            width: 100
            height: 100
            animating: fade.running
            onAnimate: function(transition) {
                animations.push(transition)
                events.push("animate")
                transitioningInAnimate = transitioning
                if (runAnimation)
                    fade.restart()
            }
            onItemChanged: events.push("itemChanged:" + status)
            onReplacedItemChanged: events.push("replacedItemChanged")
            onStatusChanged: events.push("statusChanged")
            onLoaded: events.push("loaded")
            onTransitioningChanged: events.push("transitioning:" + transitioning)
            onTransitionComplete: events.push("transitionComplete")
            onCompleteAnimation: {
                events.push("completeAnimation")
                fade.complete()
            }
            NumberAnimation {
                id: fade
                target: loader
                property: "opacity"
                from: 0
                to: 1
                duration: 100
            }
        }
    }

    Component {
        id: sourcedLoader
        AnimatedLoader {
            property int animations
            source: content
            onAnimate: animations++
        }
    }

    Component {
        id: asyncSourcedLoader
        AnimatedLoader {
            property var animated: []
            asynchronous: true
            source: content
            onAnimate: animated.push(replacedItem)
        }
    }

    SignalSpy { id: spy }

    TestCase {
        name: "AnimatedLoader"
        when: windowShown

        function create(props) {
            var l = createTemporaryObject(loaderComponent, root, props || {})
            verify(l)
            return l
        }

        function test_defaults() {
            var l = create()
            compare(l.active, true)
            compare(l.transitionEnabled, true)
            compare(l.transitioning, false)
        }

        // animate() always gets "", whatever load() was given.
        function test_animate_argument_is_empty() {
            var l = create()
            l.load(content, "push", {})
            compare(l.status, AnimatedLoader.Ready)
            l.load(other, "pop", {})
            compare(l.animations, ["", ""])
        }

        // Ready: itemChanged, replacedItemChanged, animate, statusChanged, loaded.
        function test_ready_order() {
            var l = create({ "runAnimation": false })
            l.load(content)
            l.events = []
            l.load(other)
            compare(l.events, ["transitioning:true", "statusChanged", // Loading
                               "itemChanged:1", "replacedItemChanged", "animate",
                               "replacedItemChanged", "transitioning:false", "transitionComplete",
                               "statusChanged", "loaded"])
        }

        // transitioning from the load of a new source until the animation
        // ends, then transitionComplete.
        function test_transitioning_and_complete() {
            var l = create()
            spy.target = null; spy.signalName = "transitionComplete"; spy.target = l; spy.clear()
            l.load(content)
            compare(l.transitioningInAnimate, true)
            compare(l.transitioning, true)
            verify(l.animating)
            compare(spy.count, 0)
            tryCompare(l, "transitioning", false, 2000)
            compare(spy.count, 1)
            compare(l.events[l.events.length - 2], "transitioning:false")
            compare(l.events[l.events.length - 1], "transitionComplete")
        }

        // With no animation the transition ends at once.
        function test_transition_without_animation() {
            var l = create({ "runAnimation": false })
            spy.target = null; spy.signalName = "transitionComplete"; spy.target = l; spy.clear()
            l.load(content)
            compare(l.transitioning, false)
            compare(spy.count, 1)
        }

        // transitionEnabled false: no animate(), the old item goes at once, but
        // transitioningChanged and transitionComplete still come.
        function test_transition_disabled() {
            var l = create({ "transitionEnabled": false })
            l.load(content)
            var first = l.item
            verify(first)
            l.events = []
            l.load(other)
            compare(l.animations.length, 0)
            compare(l.animating, false)
            compare(l.transitioning, false)
            compare(l.replacedItem, null)
            verify(l.item !== first)
            verify(l.events.indexOf("transitioning:true") >= 0)
            verify(l.events.indexOf("transitionComplete") > l.events.indexOf("transitioning:false"))
        }

        // Until written, transitionEnabled follows visible.
        function test_transition_enabled_follows_visible() {
            var l = create({ "visible": false })
            compare(l.transitionEnabled, false)
            l.visible = true
            compare(l.transitionEnabled, true)
            l.load(content)
            compare(l.animations.length, 1)
            l.transitionEnabled = true
            l.visible = false
            compare(l.transitionEnabled, true, "written: no longer follows")
            l.transitionEnabled = undefined   // reset
            compare(l.transitionEnabled, false, "reset: follows visible again")
        }

        // transitionEnabled going false during an animation completes it.
        function test_transition_disabled_while_animating() {
            var l = create()
            l.load(content)
            verify(l.animating)
            l.transitionEnabled = false
            verify(l.events.indexOf("completeAnimation") >= 0)
            compare(l.animating, false)
            compare(l.transitioning, false)
        }

        // active false unloads (no item, status Null); true loads the
        // remembered source again.
        function test_active_false_unloads() {
            var l = create({ "runAnimation": false })
            spy.target = null; spy.signalName = "activeChanged"; spy.target = l; spy.clear()
            l.load(content)
            verify(l.item)
            l.active = false
            compare(spy.count, 1)
            // Unloaded on the next polish, not at once.
            verify(l.item)
            tryCompare(l, "item", null)
            compare(l.status, AnimatedLoader.Null)
            l.load(other)
            wait(0)
            compare(l.item, null, "not active: nothing loads")
            l.active = true
            verify(l.item)
            compare(l.item.width, 20)
            compare(l.status, AnimatedLoader.Ready)
        }

        // Unload: status Null before the swap signals (their handlers read
        // it), statusChanged last.
        function test_unload_order() {
            var l = create({ "runAnimation": false })
            l.load(content)
            l.events = []
            l.active = false
            tryCompare(l, "item", null)
            compare(l.events, ["itemChanged:0", "replacedItemChanged", "animate",
                               "replacedItemChanged", "statusChanged"])
        }

        // load() while not active: transitioning := false silently (no
        // transitioningChanged, no transitionComplete) and the item stays
        // until the next polish.
        function test_load_while_inactive() {
            var l = create({ "runAnimation": false })
            l.load(content)
            l.runAnimation = true
            l.load(other)
            verify(l.transitioning)
            verify(l.animating)
            l.active = false
            l.events = []
            l.load(content)
            compare(l.transitioning, false)
            compare(l.events, [], "silent")
            verify(l.item, "not unloaded at once")
            tryCompare(l, "item", null)
            tryCompare(l, "animating", false)
            compare(l.events.indexOf("transitioning:false"), -1)
            compare(l.events.indexOf("transitionComplete"), -1)
        }

        // With no item there is nothing to swap: an unload leaves
        // transitioning as it is.
        function test_unload_without_item_keeps_transitioning() {
            var l = create({ "asynchronous": true })
            l.load(content)
            verify(l.transitioning)
            compare(l.status, AnimatedLoader.Loading)
            l.load(undefined)
            compare(l.item, null)
            compare(l.status, AnimatedLoader.Null)
            compare(l.transitioning, true)
            compare(l.events.indexOf("transitionComplete"), -1)
        }

        // An asynchronous first load that finishes after completion is
        // animated (no replaced item).
        function test_async_first_load_animated() {
            var l = createTemporaryObject(asyncSourcedLoader, root)
            tryVerify(function() { return l.item !== null })
            compare(l.animated.length, 1)
            compare(l.animated[0], null)
        }

        // The first load, inside the loader's completion, is not animated.
        function test_first_load_not_animated() {
            var l = createTemporaryObject(sourcedLoader, root)
            verify(l.item)
            compare(l.animations, 0)
            l.source = other
            compare(l.animations, 1)
        }
    }
}
