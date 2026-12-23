// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader (Sailfish.Silica.private): active (false unloads),
// transitionEnabled (follows visible until written; false swaps at once but
// still ends the transition), transitioning, transitionComplete, the ready
// order (itemChanged, replacedItemChanged, animate, statusChanged, loaded),
// animate's argument (always ""), the first load not animated, the load at
// the next polish (a zero-delay timer without a window), the Loading status
// (never announced for a synchronous load; announced when the polish has
// started an asynchronous creation), completeAnimation only from the
// transitionEnabled rule.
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

    // Logs every status it announces, from its first load (in completion).
    Component {
        id: statusLogger
        AnimatedLoader {
            property var statuses: []
            property var events: []
            source: content
            onStatusChanged: { statuses.push(status); events.push("status:" + status) }
            onInitializeItem: events.push("initializeItem")
            onItemChanged: events.push("itemChanged")
            onLoaded: events.push("loaded")
            onTransitioningChanged: events.push("transitioning:" + transitioning)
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

        // load(), `source` and `active` only request the polish that loads:
        // wait for it.
        function settle(l) {
            verify(waitForPolish(l, 2000), "the load ran in the polish")
        }
        function loadNow(l, source, transition, properties) {
            if (properties !== undefined)
                l.load(source, transition, properties)
            else if (transition !== undefined)
                l.load(source, transition)
            else
                l.load(source)
            settle(l)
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
            loadNow(l, content, "push", {})
            compare(l.status, AnimatedLoader.Ready)
            loadNow(l, other, "pop", {})
            compare(l.animations, ["", ""])
        }

        // Ready: itemChanged, replacedItemChanged, animate, statusChanged,
        // loaded; a synchronous load announces no Loading. Only
        // transitioning comes at the load() itself, the rest at the polish.
        function test_ready_order() {
            var l = create({ "runAnimation": false })
            loadNow(l, content)
            var first = l.item
            l.events = []
            l.load(other)
            compare(l.events, ["transitioning:true"])
            compare(l.item, first, "not loaded at once")
            verify(isPolishScheduled(l))
            settle(l)
            compare(l.events, ["transitioning:true",
                               "itemChanged:1", "replacedItemChanged", "animate",
                               "replacedItemChanged", "transitioning:false", "transitionComplete",
                               "statusChanged", "loaded"])
        }

        // Loads requested before the polish make one load, of the last
        // source.
        function test_loads_before_polish_coalesce() {
            var l = createTemporaryObject(statusLogger, root, { "source": undefined })
            l.events = []
            l.load(content)
            l.load(other)
            settle(l)
            compare(l.item.width, 20)
            compare(l.events.filter(function(e) { return e === "initializeItem" }).length, 1)
        }

        // With no window to polish it, the loader loads on a zero-delay
        // timer.
        function test_load_without_window() {
            var l = createTemporaryObject(loaderComponent, null, { "runAnimation": false })
            verify(l)
            l.load(content)
            compare(l.item, null, "not loaded at once")
            tryVerify(function() { return l.item !== null }, 1000)
            compare(l.status, AnimatedLoader.Ready)
        }

        // transitioning from the load of a new source until the animation
        // ends, then transitionComplete.
        function test_transitioning_and_complete() {
            var l = create()
            spy.target = null; spy.signalName = "transitionComplete"; spy.target = l; spy.clear()
            loadNow(l, content)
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
            loadNow(l, content)
            compare(l.transitioning, false)
            compare(spy.count, 1)
        }

        // transitionEnabled false: no animate(), the old item goes at once, but
        // transitioningChanged and transitionComplete still come.
        function test_transition_disabled() {
            var l = create({ "transitionEnabled": false })
            loadNow(l, content)
            var first = l.item
            verify(first)
            l.events = []
            loadNow(l, other)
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
            loadNow(l, content)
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
            loadNow(l, content)
            verify(l.animating)
            l.transitionEnabled = false
            verify(l.events.indexOf("completeAnimation") >= 0)
            compare(l.animating, false)
            compare(l.transitioning, false)
        }

        // completeAnimation comes only from the transitionEnabled rule: a
        // new load while an animation runs does not emit it.
        function test_new_load_while_animating_no_complete_animation() {
            var l = create()
            loadNow(l, content)
            verify(l.animating)
            l.events = []
            loadNow(l, other)
            compare(l.events.indexOf("completeAnimation"), -1)
            compare(l.item.width, 20)
            tryCompare(l, "animating", false, 2000)
        }

        // active false unloads (no item, status Null); true loads the
        // remembered source again.
        function test_active_false_unloads() {
            var l = create({ "runAnimation": false })
            spy.target = null; spy.signalName = "activeChanged"; spy.target = l; spy.clear()
            loadNow(l, content)
            verify(l.item)
            l.active = false
            compare(spy.count, 1)
            // Unloaded on the next polish, not at once.
            verify(l.item)
            tryCompare(l, "item", null)
            compare(l.status, AnimatedLoader.Null)
            loadNow(l, other)
            compare(l.item, null, "not active: nothing loads")
            l.active = true
            compare(l.item, null, "loads on the next polish, not at once")
            settle(l)
            verify(l.item)
            compare(l.item.width, 20)
            compare(l.status, AnimatedLoader.Ready)
        }

        // Unload: status Null before the swap signals (their handlers read
        // it), statusChanged last.
        function test_unload_order() {
            var l = create({ "runAnimation": false })
            loadNow(l, content)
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
            loadNow(l, content)
            l.runAnimation = true
            loadNow(l, other)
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
            l.load(undefined)
            settle(l)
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
            settle(l)
            compare(l.animations, 1)
        }

        // Measured 23/12: a synchronous load announces no Loading status,
        // neither the first one (inside the completion) nor a later one;
        // only statusChanged(Ready), after itemChanged.
        function test_sync_first_load_no_loading_status() {
            var l = createTemporaryObject(statusLogger, root)
            verify(l.item)
            compare(l.statuses, [AnimatedLoader.Ready])
            compare(l.events, ["initializeItem", "itemChanged", "status:1", "loaded"])
        }

        // ... and a later one: transitioning at the assignment, the load at
        // the next polish (measured: ~10 ms later). This logger runs no
        // animation, so the transition ends inside the swap, before
        // statusChanged (as in test_ready_order).
        function test_sync_later_load_no_loading_status() {
            var l = createTemporaryObject(statusLogger, root, { "source": undefined })
            compare(l.status, AnimatedLoader.Null)
            l.events = []
            l.statuses = []
            l.source = other
            compare(l.events, ["transitioning:true"])
            compare(l.status, AnimatedLoader.Null)
            settle(l)
            compare(l.status, AnimatedLoader.Ready)
            compare(l.statuses, [AnimatedLoader.Ready])
            compare(l.events, ["transitioning:true", "initializeItem", "itemChanged",
                               "transitioning:false", "status:1", "loaded"])
            // A second synchronous load: Ready again, still no Loading.
            l.statuses = []
            loadNow(l, content)
            compare(l.statuses, [AnimatedLoader.Ready])
        }

        // Asynchronous: statusChanged(Loading) once the creation has
        // started: inside the completion for the first load; for a later
        // assignment at the polish, not at the assignment. Then Ready.
        function test_async_loading_after_creation_starts() {
            var l = createTemporaryObject(statusLogger, root, { "asynchronous": true })
            compare(l.statuses, [AnimatedLoader.Loading])
            compare(l.events, ["status:2"])
            tryCompare(l, "status", AnimatedLoader.Ready)
            compare(l.statuses, [AnimatedLoader.Loading, AnimatedLoader.Ready])
            l.events = []
            l.statuses = []
            l.source = other
            compare(l.events, ["transitioning:true"], "no Loading at the assignment")
            compare(l.status, AnimatedLoader.Ready)
            settle(l)
            compare(l.events.slice(0, 2), ["transitioning:true", "status:2"])
            tryCompare(l, "status", AnimatedLoader.Ready)
            compare(l.statuses, [AnimatedLoader.Loading, AnimatedLoader.Ready])
        }

        // A load started from a handler of a synchronous load announces its
        // own Loading once; the first load adds none.
        function test_nested_async_load_announces_loading_once() {
            var l = createTemporaryObject(statusLogger, root, { "source": undefined })
            var nested = false
            l.loaded.connect(function() {
                if (!nested) {
                    nested = true
                    l.asynchronous = true
                    l.load(other)
                }
            })
            l.statuses = []
            l.load(content)
            tryVerify(function() { return l.statuses.length >= 3 }, 2000)
            compare(l.statuses, [AnimatedLoader.Ready, AnimatedLoader.Loading, AnimatedLoader.Ready])
            compare(l.item.width, 20)
        }
    }
}
