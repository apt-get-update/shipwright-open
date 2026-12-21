// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// SlideableBase (Sailfish.Silica.private): current and alternate items and
// the Slide state they keep (view, offset, isCurrent, isExposed) and its
// signal order, flow, the page cache (cache(), cacheSize, cacheExpiry,
// eviction with remove()), the signals C++ leaves to the QML.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600

    Component {
        id: slideable
        SlideableBase {
            width: 400
            height: 600
            Item { objectName: "child" }
        }
    }
    Component {
        id: page
        Item {}
    }

    SignalSpy { id: spy }
    SignalSpy { id: spy2 }

    TestCase {
        name: "Slideable"
        when: windowShown

        function create() {
            var v = createTemporaryObject(slideable, root)
            verify(v)
            return v
        }
        function pages(v, n) {
            var list = []
            for (var i = 0; i < n; ++i)
                list.push(createTemporaryObject(page, v, { "objectName": "p" + i, "x": 10 * i, "y": 100 * i }))
            return list
        }
        function evicted(list) {
            var out = []
            for (var i = 0; i < list.length; ++i) {
                if (!list[i].Slide.inCache)
                    out.push(i)
            }
            return out
        }

        function test_defaults_and_setters() {
            var v = create()
            compare(v.currentItem, null)
            compare(v.alternateItem, null)
            compare(v.flow, Slide.LeftToRight)
            compare(v.cacheSize, 3)
            compare(v.cacheExpiry, 0)
            // defaultProperty: data
            compare(v.children.length, 1)
            compare(v.children[0].objectName, "child")

            spy.target = null; spy.signalName = "flowChanged"; spy.target = v; spy.clear()
            v.flow = Slide.TopToBottom
            compare(v.flow, 90)
            compare(spy.count, 1)
            v.flow = Slide.TopToBottom
            compare(spy.count, 1)

            var props = [["cacheSize", 2, "cacheSizeChanged"], ["cacheExpiry", 500, "cacheExpiryChanged"]]
            for (var i = 0; i < props.length; ++i) {
                spy.target = null; spy.signalName = props[i][2]; spy.target = v; spy.clear()
                v[props[i][0]] = props[i][1]
                compare(v[props[i][0]], props[i][1])
                compare(spy.count, 1, props[i][2])
                v[props[i][0]] = props[i][1]
                compare(spy.count, 1, props[i][2] + " only on a change")
            }
        }

        function test_current_item_sets_slide_state() {
            var v = create()
            var p = pages(v, 2)
            spy.target = null; spy.signalName = "currentItemChanged"; spy.target = v; spy.clear()
            v.currentItem = p[0]
            compare(spy.count, 1)
            compare(p[0].Slide.view, v)
            compare(p[0].Slide.isCurrent, true)
            compare(p[0].Slide.isExposed, true)

            v.currentItem = p[1]
            compare(p[0].Slide.isCurrent, false)
            compare(p[0].Slide.isExposed, false)
            compare(p[1].Slide.isCurrent, true)
            compare(p[1].Slide.isExposed, true)
            compare(spy.count, 2)
        }

        // Old current: isExposed then its currentItemChanged; new current:
        // view, offset, then exposed and its currentItemChanged; the view's
        // currentItemChanged last.
        function test_current_item_signal_order() {
            var v = create()
            var p = pages(v, 2)
            v.currentItem = p[0]
            var order = []
            var conns = [
                [p[0].Slide.exposedChanged, function() { order.push("old exposed") }],
                [p[0].Slide.currentItemChanged, function() { order.push("old current") }],
                [p[1].Slide.viewChanged, function() { order.push("new view") }],
                [p[1].Slide.offsetChanged, function() { order.push("new offset") }],
                [p[1].Slide.exposedChanged, function() { order.push("new exposed") }],
                [p[1].Slide.currentItemChanged, function() { order.push("new current") }],
                [v.currentItemChanged, function() { order.push("view") }]]
            for (var i = 0; i < conns.length; ++i)
                conns[i][0].connect(conns[i][1])
            v.currentItem = p[1]
            for (i = 0; i < conns.length; ++i)
                conns[i][0].disconnect(conns[i][1])
            compare(order, ["old exposed", "old current", "new view", "new offset",
                            "new exposed", "new current", "view"])
        }

        // The view takes over a page whatever its view was.
        function test_setters_set_the_view() {
            var a = create(), b = create()
            var p = pages(a, 2)
            p[0].Slide._view = a
            b.currentItem = p[0]
            compare(p[0].Slide.view, b)
            p[1].Slide._view = a
            b._alternateItem = p[1]
            compare(p[1].Slide.view, b)
        }

        // offset mirrors x (flow 0/180) or y (flow 90/270) when an item is
        // set and when flow changes.
        function test_offset_mirrors_position() {
            var v = create()
            var p = pages(v, 3)
            v.currentItem = p[1]
            compare(p[1].Slide.offset, 10)
            v._alternateItem = p[2]
            compare(p[2].Slide.offset, 20)
            v.flow = Slide.BottomToTop
            compare(p[1].Slide.offset, 100)
            compare(p[2].Slide.offset, 200)
            v.flow = Slide.RightToLeft
            compare(p[1].Slide.offset, 10)
        }

        // While the Slide has a view, offset follows the page's x (flow
        // 0/180) or y (flow 90/270) on every move; the other axis, a size
        // change or a page without a view: nothing.
        function test_offset_follows_moves() {
            var v = create()
            var p = pages(v, 2)
            v.currentItem = p[0]
            var s = p[0].Slide
            spy.target = null; spy.signalName = "offsetChanged"; spy.target = s; spy.clear()
            p[0].x = 55
            compare(s.offset, 55)
            compare(spy.count, 1)
            p[0].y = 77
            p[0].width = 300
            compare(s.offset, 55, "y and size do not count for a horizontal flow")
            compare(spy.count, 1)
            v.flow = Slide.TopToBottom
            compare(s.offset, 77)
            p[0].y = 33
            compare(s.offset, 33)
            p[0].x = 1
            compare(s.offset, 33)
            // No view: the position is not followed.
            var t = p[1].Slide
            t._offset = 5
            p[1].x = 99
            p[1].y = 99
            compare(t.offset, 5)
        }

        // alternateItem is read-only; `_alternateItem` writes it. The
        // alternate page is exposed but not current.
        function test_alternate_item() {
            var v = create()
            var p = pages(v, 2)
            v.currentItem = p[0]
            spy.target = null; spy.signalName = "alternateItemChanged"; spy.target = v; spy.clear()
            v._alternateItem = p[1]
            compare(v.alternateItem, p[1])
            compare(spy.count, 1)
            compare(p[1].Slide.view, v)
            compare(p[1].Slide.isExposed, true)
            compare(p[1].Slide.isCurrent, false)
            var threw = false
            try { v.alternateItem = null } catch (e) { threw = true }
            verify(threw, "alternateItem is read-only")
            // The old current as the alternate: no longer current, still exposed.
            v._alternateItem = p[0]
            compare(p[1].Slide.isExposed, false)
            v.currentItem = p[1]
            compare(p[0].Slide.isCurrent, false)
            compare(p[0].Slide.isExposed, true, "still the alternate")
            v._alternateItem = null
            compare(p[0].Slide.isExposed, false)
        }

        // cache() sets inCache (already true by default: no signal), and not
        // the view nor the alternate item.
        function test_cache_sets_nothing_else() {
            var v = create()
            var p = pages(v, 1)
            spy.target = null; spy.signalName = "inCacheChanged"; spy.target = p[0].Slide; spy.clear()
            v.cache(p[0])
            compare(p[0].Slide.inCache, true)
            compare(spy.count, 0)
            compare(p[0].Slide.view, null)
            compare(v.alternateItem, null)
            compare(p[0].Slide.isExposed, false)
        }

        // Eviction only when the expiry timer fires (cacheExpiry 0: at the next
        // turn of the event loop), never on insert; the first cacheSize most
        // recent pages stay, and so do current and alternate further back;
        // keepAlive is not consulted.
        function test_eviction_on_timer_only() {
            var v = create()
            v.cacheSize = 2
            var p = pages(v, 5)
            v._alternateItem = p[4]   // no timer while there is an alternate
            v.currentItem = p[0]
            p[1].Slide.keepAlive = true
            v.cache(p[1]); v.cache(p[2]); v.cache(p[3])
            // Most recent first: p3 p2 p1 p0 (current) p4 (alternate)
            compare(evicted(p), [], "nothing on insert")
            wait(50)
            compare(evicted(p), [], "no timer while there is an alternate")
            v._alternateItem = null   // starts it
            compare(evicted(p), [], "not yet")
            tryCompare(p[1].Slide, "inCache", false, 1000)
            compare(evicted(p), [1, 4], "p1 (keepAlive not consulted) and p4, no longer alternate")
        }

        // Eviction: remove(), then inCache false, then inCacheChanged.
        function test_eviction_order() {
            var v = create()
            v.cacheSize = 0
            v.cacheExpiry = 100
            var p = pages(v, 1)
            var order = []
            var s = p[0].Slide
            var f1 = function() { order.push("remove:" + s.inCache) }
            var f2 = function() { order.push("inCacheChanged:" + s.inCache) }
            s.remove.connect(f1)
            s.inCacheChanged.connect(f2)
            v.cache(p[0])
            compare(order, [])
            tryCompare(s, "inCache", false, 1000)
            s.remove.disconnect(f1)
            s.inCacheChanged.disconnect(f2)
            compare(order, ["remove:true", "inCacheChanged:false"])
        }

        // cacheExpiry: the timer runs from the first cache() with no
        // alternate; another cache() while it runs does not restart it.
        function test_cache_expiry_not_restarted() {
            var v = create()
            v.cacheSize = 1
            v.cacheExpiry = 300
            var p = pages(v, 2)
            v.cache(p[0])
            wait(150)
            v.cache(p[1])
            compare(p[0].Slide.inCache, true)
            wait(220)
            compare(p[0].Slide.inCache, false, "fired 300 ms after the first cache()")
            compare(p[1].Slide.inCache, true, "within cacheSize")
        }

        // A re-cached page moves to the front.
        function test_recache_refreshes() {
            var v = create()
            v.cacheSize = 1
            v.cacheExpiry = 50
            var p = pages(v, 2)
            v.cache(p[0]); v.cache(p[1]); v.cache(p[0])
            tryCompare(p[1].Slide, "inCache", false, 1000)
            compare(p[0].Slide.inCache, true)
        }

        // exposedChanged and createAdjacentItem: signals for the QML; C++
        // never emits them.
        function test_qml_signals() {
            var v = create()
            var p = pages(v, 2)
            spy2.target = null; spy2.signalName = "exposedChanged"; spy2.target = v; spy2.clear()
            v.currentItem = p[0]
            v._alternateItem = p[1]
            compare(spy2.count, 0)
            spy.target = null; spy.signalName = "createAdjacentItem"; spy.target = v; spy.clear()
            verify(spy.valid)
            v.createAdjacentItem(p[0], Slide.Forward)
            compare(spy.count, 1)
            compare(spy.signalArguments[0][0], p[0])
            compare(spy.signalArguments[0][1], 1)
        }
    }
}
