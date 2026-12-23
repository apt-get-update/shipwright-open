// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader's attached object (AnimatedLoader.status, .errorString,
// .asynchronous on an item) is the item's report to the loader, not a
// mirror of it: status (default Ready) and errorString are written by the
// item only; the loader writes only `asynchronous`, once, when it makes the
// item. At Ready time Loading makes the loader wait (until Ready: the Ready
// order; until Error: the load fails), Error or Null fails the load at
// once. A waiting item is not drawn. errorString is not on the loader.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600
    property int waitingDestroyed: 0
    property int failedDestroyed: 0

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
        Rectangle {
            width: 100; height: 100
            color: "red"
            Component.onCompleted: AnimatedLoader.status = AnimatedLoader.Loading
            Component.onDestruction: root.waitingDestroyed++
            function ready() { AnimatedLoader.status = AnimatedLoader.Ready }
            function stillLoading() { AnimatedLoader.status = AnimatedLoader.Loading }
            function setNull() { AnimatedLoader.status = AnimatedLoader.Null }
            function fail(message) {
                AnimatedLoader.errorString = message
                AnimatedLoader.status = AnimatedLoader.Error
            }
        }
    }

    Component {
        id: nullAtReady
        Item { Component.onCompleted: AnimatedLoader.status = AnimatedLoader.Null }
    }

    // Fails at Ready time; red so a grab shows whether it is drawn.
    Component {
        id: errorAtReady
        Rectangle {
            width: 100; height: 100
            color: "red"
            Component.onCompleted: {
                AnimatedLoader.errorString = "boom"
                AnimatedLoader.status = AnimatedLoader.Error
            }
            Component.onDestruction: root.failedDestroyed++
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
            property var itemStatusAtError
            width: 100
            height: 100
            onInitializeItem: function(item) { initialized = item }
            onItemChanged: events.push("itemChanged")
            onStatusChanged: events.push("statusChanged:" + status)
            onLoaded: events.push("loaded")
            onAnimate: events.push("animate")
            onError: function(errorString) {
                events.push("error:" + errorString)
                itemStatusAtError = item ? item.AnimatedLoader.status : undefined
            }
        }
    }

    Item {
        id: outside
        readonly property var loaderStatus: AnimatedLoader.status
        readonly property var loaderAsynchronous: AnimatedLoader.asynchronous
        readonly property var loaderError: AnimatedLoader.errorString
    }

    Canvas {
        id: probe
        width: 100; height: 100
        visible: false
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

        // load() only requests the polish that loads: wait for it.
        function loadNow(l, source, transition, properties) {
            if (properties !== undefined)
                l.load(source, transition, properties)
            else if (transition !== undefined)
                l.load(source, transition)
            else
                l.load(source)
            verify(waitForPolish(l, 2000), "the load ran in the polish")
        }

        // A loader with a plain first item, then a waiting one.
        function waiting() {
            var l = create()
            loadNow(l, plain)
            verify(l.item)
            l.events = []
            loadNow(l, deferring)
            var deferred = l.initialized
            verify(deferred && deferred !== l.item)
            compare(l.status, AnimatedLoader.Loading)
            return { "loader": l, "first": l.item, "deferred": deferred }
        }

        // Defaults: Ready, no error string, not asynchronous.
        function test_defaults() {
            verify(outside.loaderStatus === AnimatedLoader.Ready)
            verify(outside.loaderAsynchronous === false)
            verify(outside.loaderError === "")
        }

        function test_loaded_item_attached() {
            var l = create()
            loadNow(l, plain)
            verify(l.item)
            compare(l.item.loaderStatus, AnimatedLoader.Ready)
            compare(l.item.loaderAsynchronous, false)
            compare(l.item.loaderError, "")
        }

        // The loader never writes its status or error string into the
        // attached object: not on a new load, not on an error.
        function test_loader_never_writes_status() {
            var l = create()
            loadNow(l, plain)
            loadNow(l, nullAtReady)
            compare(l.status, AnimatedLoader.Error)
            compare(l.itemStatusAtError, AnimatedLoader.Ready, "the current item's report, untouched")
            loadNow(l, plain)
            var second = l.item
            loadNow(l, deferring)
            compare(l.status, AnimatedLoader.Loading)
            compare(second.loaderStatus, AnimatedLoader.Ready)
            compare(second.loaderError, "")
        }

        // asynchronous is copied once, when the item is made.
        function test_asynchronous_copied_once() {
            var l = create()
            loadNow(l, plain)
            var item = l.item
            compare(item.loaderAsynchronous, false)
            l.asynchronous = true
            compare(item.loaderAsynchronous, false)
        }

        function test_asynchronous_load_copied() {
            var l = create({ "asynchronous": true })
            loadNow(l, plain)
            tryVerify(function() { return l.item !== null })
            compare(l.item.loaderAsynchronous, true)
            l.asynchronous = false
            compare(l.item.loaderAsynchronous, true)
        }

        // status and errorString are writable and notify; a current item's
        // write does not reach the loader.
        function test_writable_and_notify() {
            var l = create()
            loadNow(l, withCallback)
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
            compare(l.status, AnimatedLoader.Ready)
            compare(l.item.AnimatedLoader, att)
        }

        // Loading at Ready time: the loader waits, nothing emitted, the
        // current item kept; Ready later: the Ready order, then the
        // attached statusChanged.
        function test_wait_then_ready() {
            var w = waiting()
            var l = w.loader
            compare(l.item, w.first)
            compare(l.events.indexOf("loaded"), -1)
            wait(50)
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, w.first)
            l.events = []
            w.deferred.AnimatedLoader.statusChanged.connect(function() { l.events.push("attached") })
            w.deferred.ready()
            compare(l.item, w.deferred)
            compare(l.status, AnimatedLoader.Ready)
            compare(l.events, ["itemChanged", "animate", "statusChanged:1", "loaded", "attached"])
        }

        // Error while waiting: the load fails with the item's errorString,
        // the waiting item goes, the current item is swapped out.
        function test_wait_then_error() {
            var w = waiting()
            var l = w.loader
            l.events = []
            var destroyedBefore = root.waitingDestroyed
            w.deferred.AnimatedLoader.statusChanged.connect(function() { l.events.push("attached") })
            w.deferred.fail("boom")
            compare(l.status, AnimatedLoader.Error)
            compare(l.item, null)
            compare(l.events, ["error:boom", "itemChanged", "animate", "statusChanged:3", "attached"])
            tryVerify(function() { return root.waitingDestroyed === destroyedBefore + 1 }, 1000,
                      "the waiting item is deleted")
        }

        // Null or Loading written while waiting: the loader keeps waiting.
        function test_null_or_loading_later_keeps_waiting() {
            var w = waiting()
            var l = w.loader
            l.events = []
            w.deferred.setNull()
            w.deferred.stillLoading()
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, w.first)
            compare(l.events, [])
            w.deferred.ready()
            compare(l.item, w.deferred)
            compare(l.status, AnimatedLoader.Ready)
        }

        // Null or Error at Ready time: the load fails at once.
        function test_null_at_ready_fails() {
            var l = create()
            loadNow(l, plain)
            l.events = []
            loadNow(l, nullAtReady)
            compare(l.status, AnimatedLoader.Error)
            compare(l.item, null)
            compare(l.events, ["error:", "itemChanged", "animate", "statusChanged:3"])
        }

        // A load requested from an error() handler runs in the re-polish,
        // inside the failure: the current item is not swapped out to none
        // (PageStack's onError sets an error page as the source).
        function test_load_from_error_handler_runs_at_once() {
            var l = create()
            loadNow(l, plain)
            var reloaded = false
            l.error.connect(function() {
                if (!reloaded) {
                    reloaded = true
                    l.source = plain
                }
            })
            l.events = []
            loadNow(l, nullAtReady)
            verify(reloaded)
            compare(l.status, AnimatedLoader.Ready)
            verify(l.item)
            compare(l.events.indexOf("statusChanged:3"), -1, "no Error announced")
            compare(l.events[0], "error:")
        }

        function test_error_at_ready_fails() {
            var l = create()
            loadNow(l, errorAtReady)
            compare(l.status, AnimatedLoader.Error)
            compare(l.item, null)
            verify(l.events.indexOf("error:boom") >= 0)
        }

        // The item that failed at Ready time is not deleted: it stays a
        // culled (not drawn) child of the loader, past the next load and
        // unload, and goes with the loader.
        function test_failed_at_ready_kept_hidden() {
            var l = create()
            var before = root.failedDestroyed
            loadNow(l, errorAtReady)
            var failedItem = l.initialized
            verify(failedItem)
            compare(l.status, AnimatedLoader.Error)
            compare(l.item, null)
            wait(50)
            gc()
            wait(50)
            compare(root.failedDestroyed, before, "kept after the failure")
            compare(failedItem.parent, l, "still the loader's visual child")
            var url = ""
            verify(l.grabToImage(function(result) { url = result.url }))
            tryVerify(function() { return url !== "" })
            probe.loadImage(url)
            tryVerify(function() { return probe.isImageLoaded(url) })
            var ctx = probe.getContext("2d")
            ctx.clearRect(0, 0, 100, 100)
            ctx.drawImage(url, 0, 0)
            var px = ctx.getImageData(50, 50, 1, 1).data
            verify(!(px[0] > 200 && px[1] < 60 && px[3] > 200),
                   "not drawn: " + px[0] + "," + px[1] + "," + px[2] + "," + px[3])
            // Its later writes reach nobody.
            l.events = []
            failedItem.AnimatedLoader.status = AnimatedLoader.Ready
            compare(l.events, [])
            compare(l.item, null)
            loadNow(l, plain)
            verify(l.item && l.item !== failedItem)
            loadNow(l, undefined)
            wait(50)
            compare(root.failedDestroyed, before, "kept past the next load and unload")
            compare(failedItem.parent, l)
            l.destroy()
            tryVerify(function() { return root.failedDestroyed === before + 1 }, 1000,
                      "goes with the loader")
        }

        // A waiting item is not drawn: no red in the loader's grab.
        function test_waiting_item_not_drawn() {
            var l = create()
            loadNow(l, deferring)
            compare(l.status, AnimatedLoader.Loading)
            var url = ""
            verify(l.grabToImage(function(result) { url = result.url }))
            tryVerify(function() { return url !== "" })
            probe.loadImage(url)
            tryVerify(function() { return probe.isImageLoaded(url) })
            var ctx = probe.getContext("2d")
            ctx.clearRect(0, 0, 100, 100)
            ctx.drawImage(url, 0, 0)
            var px = ctx.getImageData(50, 50, 1, 1).data
            verify(!(px[0] > 200 && px[1] < 60 && px[3] > 200),
                   "no red: " + px[0] + "," + px[1] + "," + px[2] + "," + px[3])
            // The probe sees red when the item is drawn.
            l.initialized.ready()
            url = ""
            verify(l.grabToImage(function(result) { url = result.url }))
            tryVerify(function() { return url !== "" })
            probe.loadImage(url)
            tryVerify(function() { return probe.isImageLoaded(url) })
            ctx.clearRect(0, 0, 100, 100)
            ctx.drawImage(url, 0, 0)
            px = ctx.getImageData(50, 50, 1, 1).data
            verify(px[0] > 200 && px[1] < 60, "red once ready: " + px[0] + "," + px[1] + "," + px[2])
        }

        // A waiting item replaced by another load before it is ready never
        // comes in.
        function test_waiting_item_superseded() {
            var l = create()
            loadNow(l, deferring)
            var deferred = l.initialized
            compare(l.status, AnimatedLoader.Loading)
            compare(l.item, null)
            verify(deferred)
            // The superseded item is deleted after the polish that drops
            // it: its Ready comes from loaded(), inside that polish.
            var eventsAfterReady
            l.loaded.connect(function() {
                if (eventsAfterReady === undefined) {
                    l.events = []
                    deferred.ready()
                    eventsAfterReady = l.events.slice()
                }
            })
            loadNow(l, plain)
            verify(eventsAfterReady !== undefined, "loaded() came")
            compare(eventsAfterReady, [], "a superseded item's Ready is ignored")
            verify(l.item)
            verify(l.item !== deferred)
            compare(l.status, AnimatedLoader.Ready)
        }

        // Unloading while an item waits drops it.
        function test_waiting_item_unloaded() {
            var l = create()
            loadNow(l, deferring)
            compare(l.status, AnimatedLoader.Loading)
            loadNow(l, undefined)
            compare(l.item, null)
            compare(l.status, AnimatedLoader.Null)
        }

        // errorString lives on the attached object, not on the loader.
        function test_error_string_not_on_loader() {
            var l = create()
            compare(l.errorString, undefined)
        }

        // Initial properties keep a function (a guard).
        function test_load_properties_js_value() {
            var l = create()
            var called = false
            loadNow(l, withCallback, "", { "callback": function() { called = true } })
            verify(l.item)
            compare(typeof l.item.callback, "function")
            l.item.callback()
            verify(called)
        }
    }
}
