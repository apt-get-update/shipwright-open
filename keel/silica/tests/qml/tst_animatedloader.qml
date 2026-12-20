// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader (Sailfish.Silica.private): active, transitionEnabled,
// transitioning, transitionComplete, loaded, and animate(transition) with
// the transition string given to load().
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
            onLoaded: events.push("loaded")
            onTransitionComplete: events.push("transitionComplete")
            onCompleteAnimation: fade.complete()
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

        // animate(transition) passes on load()'s transition.
        function test_animate_transition_argument() {
            var l = create()
            l.load(content, "push", {})
            compare(l.status, AnimatedLoader.Ready)
            compare(l.animations, ["push"])
            l.load(content, "", {})
            compare(l.animations, ["push", ""])
        }

        function test_loaded_signal() {
            var l = create({ "runAnimation": false })
            spy.clear(); spy.target = l; spy.signalName = "loaded"
            l.load(content)
            compare(spy.count, 1)
            compare(l.events[0], "loaded")
        }

        // transitioning from animate() until the animation ends, then
        // transitionComplete.
        function test_transitioning_and_complete() {
            var l = create()
            spy.clear(); spy.target = l; spy.signalName = "transitionComplete"
            l.load(content)
            compare(l.transitioningInAnimate, true)
            compare(l.transitioning, true)
            verify(l.animating)
            compare(spy.count, 0)
            tryCompare(l, "transitioning", false, 2000)
            compare(spy.count, 1)
            compare(l.events, ["loaded", "animate", "transitionComplete"])
        }

        // With no animation the transition ends at once.
        function test_transition_without_animation() {
            var l = create({ "runAnimation": false })
            spy.clear(); spy.target = l; spy.signalName = "transitionComplete"
            l.load(content)
            compare(l.transitioning, false)
            compare(spy.count, 1)
        }

        // transitionEnabled false: no animate(), the replaced item goes at once.
        function test_transition_disabled() {
            var l = create({ "transitionEnabled": false })
            l.load(content)
            var first = l.item
            verify(first)
            l.load(content)
            compare(l.animations.length, 0)
            compare(l.animating, false)
            compare(l.transitioning, false)
            compare(l.replacedItem, null)
            verify(l.item !== first)
        }

        // active false: nothing loads until it is true again.
        function test_active_gates_loading() {
            var l = create({ "active": false, "runAnimation": false })
            spy.clear(); spy.target = l; spy.signalName = "activeChanged"
            l.load(content)
            compare(l.item, null)
            compare(l.status, AnimatedLoader.Null)
            l.active = true
            compare(spy.count, 1)
            verify(l.item)
            compare(l.status, AnimatedLoader.Ready)
        }
    }
}
