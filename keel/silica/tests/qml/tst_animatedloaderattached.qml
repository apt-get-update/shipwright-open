// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader's attached object (AnimatedLoader.status, .errorString,
// .asynchronous on the loaded item): the loaded item reads the loader's
// state without a reference to it; an item that reports Loading on it holds
// the loader's readiness back until it reports Ready. errorString lives on
// the attached object, not on the loader. load() takes JS values.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600

    Component {
        id: plain
        Item {
            width: 10; height: 10
            readonly property int loaderStatus: AnimatedLoader.status
            readonly property bool loaderAsynchronous: AnimatedLoader.asynchronous
            readonly property string loaderError: AnimatedLoader.errorString
        }
    }

    // Reports Loading while it makes itself ready.
    Component {
        id: deferring
        Item {
            width: 20; height: 20
            Component.onCompleted: AnimatedLoader.status = AnimatedLoader.Loading
            function ready() { AnimatedLoader.status = AnimatedLoader.Ready }
            function stillLoading() { AnimatedLoader.status = AnimatedLoader.Loading }
        }
    }

    Component {
        id: withCallback
        Item {
            property var callback
        }
    }

    Component {
        id: loaderComponent
        AnimatedLoader {
            property var events: []
            property Item initialized
            width: 100
            height: 100
            onInitializeItem: function(item) { initialized = item }
            onItemChanged: events.push("itemChanged")
            onStatusChanged: events.push("statusChanged:" + status)
            onLoaded: events.push("loaded")
            onAnimate: events.push("animate")
        }
    }

    Item {
        id: outside
        readonly property var loaderStatus: AnimatedLoader.status
        readonly property var loaderAsynchronous: AnimatedLoader.asynchronous
    }

    SignalSpy { id: spy }

    TestCase {
        name: "AnimatedLoaderAttached"
        when: windowShown

        function create(props) {
            var l = createTemporaryObject(loaderComponent, root, props || {})
            verify(l)
            return l
        }

        // The type: status, errorString, asynchronous on the loaded item.
        function test_attached_api() {
            var l = create()
            l.load(plain)
            verify(l.item)
            compare(l.item.loaderStatus, AnimatedLoader.Ready)
            compare(l.item.loaderAsynchronous, false)
            compare(l.item.loaderError, "")
        }

        // asynchronous follows the loader's.
        function test_asynchronous_mirrored() {
            var l = create()
            l.load(plain)
            var item = l.item
            compare(item.loaderAsynchronous, false)
            l.asynchronous = true
            compare(item.loaderAsynchronous, true)
            l.asynchronous = false
            compare(item.loaderAsynchronous, false)
        }

        function test_asynchronous_load_mirrored() {
            var l = create({ "asynchronous": true })
            l.load(plain)
            tryVerify(function() { return l.item !== null })
            compare(l.item.loaderAsynchronous, true)
            compare(l.item.loaderStatus, AnimatedLoader.Ready)
        }

        // An item outside any loader: Null, not asynchronous.
        function test_outside_loader_defaults() {
            verify(outside.loaderStatus === AnimatedLoader.Null)
            verify(outside.loaderAsynchronous === false)
        }

        // status and errorString are writable and notify.
        function test_writable_and_notify() {
            var l = create()
            l.load(withCallback)
            var att = l.item.AnimatedLoader
            verify(att)
            spy.target = null; spy.signalName = "errorStringChanged"; spy.target = att; spy.clear()
            att.errorString = "bad"
            compare(att.errorString, "bad")
            compare(spy.count, 1)
            att.errorString = "bad"
            compare(spy.count, 1, "no notify on the same value")
            spy.target = null; spy.signalName = "statusChanged"; spy.target = att; spy.clear()
            att.status = AnimatedLoader.Error
            compare(att.status, AnimatedLoader.Error)
            compare(spy.count, 1)
        }

        // An item that reports Loading holds the loader's readiness back
        // until it reports Ready; then the usual Ready order runs.
        function test_item_defers_readiness() {
            var l = create()
            l.load(plain)
            var first = l.item
            l.events = []
            l.load(deferring)
            var deferred = l.initialized
            verify(deferred)
            verify(deferred !== first)
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, first, "not swapped in while it reports Loading")
            compare(l.events.indexOf("loaded"), -1)
            wait(50)
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, first)
            l.events = []
            deferred.ready()
            compare(l.item, deferred)
            compare(l.status, AnimatedLoader.Ready)
            compare(l.events, ["itemChanged", "animate", "statusChanged:1", "loaded"])
        }

        // A deferring item replaced by another load before it is ready
        // never comes in.
        function test_deferred_item_superseded() {
            var l = create()
            l.load(deferring)
            var deferred = l.initialized
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, null)
            l.load(plain)
            verify(l.item)
            verify(l.item !== deferred)
            compare(l.status, AnimatedLoader.Ready)
            l.events = []
            if (deferred)
                deferred.ready()
            compare(l.events, [], "a superseded item's Ready is ignored")
        }

        // Unloading while an item defers drops it.
        function test_deferred_item_unloaded() {
            var l = create()
            l.load(deferring)
            compare(l.status, AnimatedLoader.Loading)
            l.load(undefined)
            compare(l.item, null)
            compare(l.status, AnimatedLoader.Null)
        }

        // errorString lives on the attached object, not on the loader.
        function test_error_string_not_on_loader() {
            var l = create()
            compare(l.errorString, undefined)
        }

        // Initial properties keep a function (a guard: load() takes JS values).
        function test_load_properties_js_value() {
            var l = create()
            var called = false
            l.load(withCallback, "", { "callback": function() { called = true } })
            verify(l.item)
            compare(typeof l.item.callback, "function")
            l.item.callback()
            verify(called)
        }
    }
}
