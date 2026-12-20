// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// SlideableBase (Sailfish.Silica.private): current and alternate items and
// the Slide state they keep (view, isCurrent, isExposed), flow, the page
// cache (cache(), cacheSize, cacheExpiry, keepAlive), createAdjacentItem.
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
                list.push(createTemporaryObject(page, v, { "objectName": "p" + i }))
            return list
        }

        function test_defaults_and_flow() {
            var v = create()
            compare(v.currentItem, null)
            compare(v.alternateItem, null)
            compare(v.flow, Slide.LeftToRight)
            compare(v.cacheSize, 5)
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

            var props = [["cacheSize", 3, "cacheSizeChanged"], ["cacheExpiry", 500, "cacheExpiryChanged"]]
            for (var i = 0; i < props.length; ++i) {
                spy.target = null; spy.signalName = props[i][2]; spy.target = v; spy.clear()
                v[props[i][0]] = props[i][1]
                compare(v[props[i][0]], props[i][1])
                compare(spy.count, 1, props[i][2])
            }
        }

        function test_current_item_sets_slide_state() {
            var v = create()
            var p = pages(v, 2)
            spy.target = null; spy.signalName = "currentItemChanged"; spy.target = v; spy.clear()
            spy2.target = null; spy2.signalName = "exposedChanged"; spy2.target = v; spy2.clear()
            v.currentItem = p[0]
            compare(spy.count, 1)
            compare(spy2.count, 1)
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
            v._alternateItem = null
            compare(p[1].Slide.isExposed, false)
        }

        // A page that has a view keeps it.
        function test_view_not_taken_over() {
            var a = create(), b = create()
            var p = pages(a, 1)
            p[0].Slide._view = a
            b.currentItem = p[0]
            compare(p[0].Slide.view, a)
        }

        function test_cache_sets_in_cache() {
            var v = create()
            var p = pages(v, 1)
            spy.target = null; spy.signalName = "inCacheChanged"; spy.target = p[0].Slide; spy.clear()
            v.cache(p[0])
            compare(p[0].Slide.inCache, true)
            compare(p[0].Slide.view, v)
            compare(spy.count, 1)
            v.cache(p[0])
            compare(spy.count, 1, "cached again: no change")
        }

        // cacheSize bounds the cache: the least recently used page leaves
        // it, never the current, alternate or keepAlive one.
        function test_cache_size_bound() {
            var v = create()
            v.cacheSize = 2
            var p = pages(v, 4)
            v.cache(p[0]); v.cache(p[1])
            v.cache(p[0])          // p0 most recent again
            v.cache(p[2])          // p1 is the least recently used
            compare(p[1].Slide.inCache, false)
            compare(p[0].Slide.inCache, true)
            compare(p[2].Slide.inCache, true)

            v.currentItem = p[0]
            p[2].Slide.keepAlive = true
            v.cache(p[3])
            // p0 is current and p2 keepAlive: both stay; with the bound
            // reached the one page that may go is p3.
            compare(p[0].Slide.inCache, true)
            compare(p[2].Slide.inCache, true)
            compare(p[3].Slide.inCache, false)

            p[2].Slide.keepAlive = false
            v.cacheSize = 1        // shrinking trims
            compare(p[2].Slide.inCache, false)
            compare(p[0].Slide.inCache, true, "current stays")
        }

        // cacheExpiry: when it runs out after the last cache(), unused cached
        // pages leave the cache; current and alternate ones stay.
        function test_cache_expiry() {
            var v = create()
            v.cacheExpiry = 100
            var p = pages(v, 3)
            v.currentItem = p[0]
            v._alternateItem = p[1]
            v.cache(p[0]); v.cache(p[1]); v.cache(p[2])
            wait(50)
            v.cache(p[2])          // restarts the timer
            wait(70)
            compare(p[2].Slide.inCache, true, "timer restarted")
            tryCompare(p[2].Slide, "inCache", false, 1000)
            compare(p[0].Slide.inCache, true)
            compare(p[1].Slide.inCache, true)
        }

        function test_no_expiry_by_default() {
            var v = create()
            var p = pages(v, 1)
            v.cache(p[0])
            wait(100)
            compare(p[0].Slide.inCache, true)
        }

        function test_create_adjacent_item_signal() {
            var v = create()
            var p = pages(v, 1)
            spy.target = null; spy.signalName = "createAdjacentItem"; spy.target = v; spy.clear()
            verify(spy.valid)
            v.createAdjacentItem(p[0], Slide.Forward)
            compare(spy.count, 1)
            compare(spy.signalArguments[0][0], p[0])
            compare(spy.signalArguments[0][1], 1)
        }
    }
}
