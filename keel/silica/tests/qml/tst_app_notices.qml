// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Notices.show() while a notice is on screen, as in Silica: the new notice
// takes the place of the current one at once, cross-faded over 200 ms, and
// goes 100 ms after its own duration. Called with any number of arguments.
// A notice stands upright on a landscape page.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        deviceOrientation: Orientation.Portrait
        initialPage: Component { Page { allowedOrientations: Orientation.All } }
    }

    Notice { id: declared; text: "Declared"; duration: 400 }

    SignalSpy { id: changedSpy; signalName: "currentNoticeChanged" }

    TestCase {
        name: "AppNotices"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        // The notice items in the window, the oldest first.
        function items(item) {
            var found = []
            var children = (item || win).children
            for (var i = 0; i < children.length; ++i) {
                if (children[i].notice !== undefined && children[i].applicationWindow !== undefined)
                    found.push(children[i])
                else
                    found = found.concat(items(children[i]))
            }
            return found
        }

        function texts() {
            return items().map(function(i) { return i.notice.text })
        }

        function settled(text) {
            tryVerify(function() {
                var n = items()
                return n.length === 1 && n[0].notice.text === text && n[0].opacity === 1
            }, 1000, "only \"" + text + "\" on screen, shown: " + texts())
            return items()[0]
        }

        function initTestCase() {
            tryVerify(function() { return win.pageStack.currentPage !== null && !win.pageStack.busy })
        }

        function cleanup() {
            Notices._dismissCurrent()
            tryVerify(function() { return items().length === 0 }, 2000)
            win.deviceOrientation = Orientation.Portrait
            tryCompare(win, "orientation", Orientation.Portrait)
        }

        function test_newOneReplaces() {
            Notices.show("one", 10000)
            settled("one")
            Notices.show("two", 10000)
            // At once: long before the first one's time is over.
            settled("two")
            // The first never comes back.
            Notices._dismissCurrent()
            tryVerify(function() { return items().length === 0 }, 1000)
        }

        function test_crossFade() {
            Notices.show("one", 10000)
            var first = settled("one")
            Notices.show("two", 10000)
            // Both are drawn while one fades out and the other in.
            tryVerify(function() { return items().length === 2 }, 1000)
            var second = items().filter(function(i) { return i !== first })[0]
            compare(second.notice.text, "two")
            compare(first.enabled, false)
            // The replaced notice lives as long as its item draws it.
            gc()
            compare(first.notice.text, "one")
            tryVerify(function() {
                return items().length === 2 && first.opacity > 0 && first.opacity < 1
                        && second.opacity > 0 && second.opacity < 1
            }, 1000)
            compare(settled("two"), second)
        }

        function test_severalAtOnce() {
            for (var i = 1; i <= 5; ++i)
                Notices.show("n" + i, 10000)
            settled("n5")
        }

        // The time on screen is the duration + 100 ms, from the last show().
        function test_time_data() {
            return [
                { tag: "300", duration: 300 },
                { tag: "600", duration: 600 }
            ]
        }
        function test_time(data) {
            Notices.show("before", 10000)
            var start = Date.now()
            Notices.show("timed", data.duration)
            compare(Notices._timer.interval, data.duration + 100)
            tryVerify(function() { return Notices._currentNotice.empty === true }, 3000)
            var shown = Date.now() - start
            verify(shown >= data.duration + 80, "shown for " + shown + " ms")
            tryVerify(function() { return items().length === 0 }, 1000)
        }

        function test_defaultTime() {
            Notices.show("default")
            compare(Notices._timer.interval, 5100)
            Notices.show("short", Notice.Short)
            compare(Notices._timer.interval, 3100)
        }

        function test_currentNotice() {
            verify(Notices._currentNotice !== undefined && Notices._currentNotice !== null)
            compare(Notices._currentNotice.empty, true)
            changedSpy.target = Notices
            changedSpy.clear()
            Notices.show("current", 10000)
            compare(changedSpy.count, 1)
            compare(Notices._currentNotice.empty, false)
            compare(Notices._currentNotice.text, "current")
            Notices._dismissCurrent()
            compare(changedSpy.count, 2)
            compare(Notices._currentNotice.empty, true)
        }

        // The calls of apps: from the text alone to all five arguments.
        function test_arguments_data() {
            return [
                { tag: "text", args: ["t"], duration: 5000, anchor: 8, dx: 0, dy: 0 },
                { tag: "duration", args: ["t", 3000], duration: 3000, anchor: 8, dx: 0, dy: 0 },
                { tag: "anchor", args: ["t", 3000, 4], duration: 3000, anchor: 4, dx: 0, dy: 0 },
                { tag: "dx", args: ["t", 3000, 5, 30], duration: 3000, anchor: 5, dx: 30, dy: 0 },
                { tag: "dy", args: ["t", 5000, 8, 0, -100], duration: 5000, anchor: 8, dx: 0, dy: -100 }
            ]
        }
        function test_arguments(data) {
            var a = data.args
            switch (a.length) {
            case 1: Notices.show(a[0]); break
            case 2: Notices.show(a[0], a[1]); break
            case 3: Notices.show(a[0], a[1], a[2]); break
            case 4: Notices.show(a[0], a[1], a[2], a[3]); break
            case 5: Notices.show(a[0], a[1], a[2], a[3], a[4]); break
            }
            var item = settled("t")
            compare(item.notice.duration, data.duration)
            compare(item.notice.anchor, data.anchor)
            compare(item.notice.horizontalOffset, data.dx)
            compare(item.notice.verticalOffset, data.dy)
            var bottom = root.height - Theme.paddingLarge - item.height
            var top = Theme.paddingLarge
            fuzzyCompare(item.mapToItem(root, 0, 0).y,
                         data.anchor & Notice.Top ? top : bottom + data.dy, 1)
        }

        function test_declaredAgain() {
            declared.show()
            var item = settled("Declared")
            wait(150)
            var start = Date.now()
            declared.show()
            tryVerify(function() { return !declared._shown }, 3000)
            verify(Date.now() - start >= 480, "its time starts again")
            verify(item)
        }

        // On a landscape page the notice is turned with it, at its foot.
        function test_landscape() {
            win.deviceOrientation = Orientation.Landscape
            tryCompare(win, "orientation", Orientation.Landscape, 2000)
            tryVerify(function() { return !win.pageStack.currentPage.orientationTransitionRunning }, 2000)
            Notices.show("turned", 10000)
            var item = settled("turned")
            // Its x axis goes down the window (90 degrees).
            tryVerify(function() {
                var a = item.mapToItem(root, 0, 0)
                var b = item.mapToItem(root, 10, 0)
                return Math.abs(b.x - a.x) < 0.5 && Math.abs(b.y - a.y - 10) < 0.5
            }, 2000)
            var c = item.mapToItem(root, item.width / 2, item.height / 2)
            fuzzyCompare(c.y, root.height / 2, 2)
            verify(c.x < root.width / 2, "at the page's foot")
        }
    }
}
