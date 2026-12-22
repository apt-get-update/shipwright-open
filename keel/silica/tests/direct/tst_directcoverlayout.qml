// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode: the cover in its cover window, as Silica's cover window lays
// it out. A cover that does not reflow (allowResize false, the default)
// keeps Theme.coverSizeLarge, scaled by window width / coverSizeLarge.width
// and centred; one that reflows (allowResize) fills the window at scale 1
// (ApplicationWindow.qml).
import QtQuick
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectCoverLayout"
    when: windowShown
    width: 200
    height: 300

    ApplicationWindow {
        id: app
        anchors.fill: parent
        cover: Component { Cover { objectName: "layoutCover" } }
    }

    function initTestCase() {
        verify(Shell.coverEnabled)
        app._coverWanted = true
        tryVerify(function() { return app._coverWindow && app._coverItem })
    }

    function resize(w, h) {
        app._coverWindow.width = w
        app._coverWindow.height = h
        tryCompare(app._coverWindow.contentItem, "width", w)
        tryCompare(app._coverWindow.contentItem, "height", h)
    }

    function test_1_scaleToFit_data() {
        var large = Theme.coverSizeLarge
        var small = Theme.coverSizeSmall
        return [
            { tag: "large", w: large.width, h: large.height },
            { tag: "small", w: small.width, h: small.height },
            { tag: "half", w: Math.round(large.width / 2), h: Math.round(large.height / 2) },
            { tag: "odd", w: large.width - 37, h: large.height - 51 }
        ]
    }

    function test_1_scaleToFit(data) {
        var item = app._coverItem
        item.allowResize = false
        resize(data.w, data.h)
        var large = Theme.coverSizeLarge
        compare(item.width, large.width)
        compare(item.height, large.height)
        compare(item.scale, data.w / large.width)
        compare(item.x, Math.trunc((data.w - large.width) / 2))
        compare(item.y, Math.trunc((data.h - large.height) / 2))
        // Uniform scale about the item's centre: centred in the window.
        var r = item.mapToItem(app._coverWindow.contentItem, 0, 0, item.width, item.height)
        fuzzyCompare(r.x + r.width / 2, data.w / 2, 1)
        fuzzyCompare(r.width, data.w, 1)
    }

    function test_2_fill() {
        var item = app._coverItem
        item.allowResize = true
        var small = Theme.coverSizeSmall
        resize(small.width, small.height)
        compare(item.scale, 1)
        compare(item.x, 0)
        compare(item.y, 0)
        compare(item.width, small.width)
        compare(item.height, small.height)
        // Back to scale-to-fit when allowResize is turned off.
        item.allowResize = false
        compare(item.width, Theme.coverSizeLarge.width)
        compare(item.scale, small.width / Theme.coverSizeLarge.width)
    }
}
