// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Cover.size follows the cover window's width, as Silica's cover window
// layout pass: Large when the window is at least Theme.coverSizeLarge wide;
// narrower, Small only for a cover that reflows (allowResize), a
// scale-to-fit cover keeps its Large design.
import QtQuick
import QtQuick.Window
import QtTest
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "CoverSize"
    when: windowShown

    Component {
        id: windowComponent
        Window {
            property alias cover: cover
            visible: true
            Cover { id: cover; anchors.fill: parent }
        }
    }

    function sizeOf(w, h, allowResize) {
        var win = createTemporaryObject(windowComponent, test,
                                        { width: w, height: h })
        verify(win)
        win.cover.allowResize = allowResize
        tryCompare(win.cover.Window, "width", w)
        return win.cover.size
    }

    function test_size_data() {
        var large = Theme.coverSizeLarge
        var small = Theme.coverSizeSmall
        return [
            // Wide enough: Large, whatever the height or allowResize.
            { tag: "large", w: large.width, h: large.height, resize: false, size: Cover.Large },
            { tag: "large-resizable", w: large.width, h: large.height, resize: true, size: Cover.Large },
            { tag: "wide-but-short", w: large.width, h: small.height, resize: true, size: Cover.Large },
            { tag: "wider-short", w: large.width + 10, h: Math.round(small.height / 2), resize: true, size: Cover.Large },
            // Narrower: Small only when the cover reflows.
            { tag: "narrow-resizable", w: large.width - 1, h: large.height, resize: true, size: Cover.Small },
            { tag: "narrow-scaled", w: large.width - 1, h: large.height, resize: false, size: Cover.Large },
            { tag: "small-resizable", w: small.width, h: small.height, resize: true, size: Cover.Small },
            { tag: "small-scaled", w: small.width, h: small.height, resize: false, size: Cover.Large }
        ]
    }

    function test_size(data) {
        compare(sizeOf(data.w, data.h, data.resize), data.size)
    }

    function test_followsAllowResize() {
        var win = createTemporaryObject(windowComponent, test,
                                        { width: Theme.coverSizeSmall.width, height: Theme.coverSizeSmall.height })
        tryCompare(win.cover.Window, "width", Theme.coverSizeSmall.width)
        compare(win.cover.size, Cover.Large)
        win.cover.allowResize = true
        compare(win.cover.size, Cover.Small)
        win.cover.allowResize = false
        compare(win.cover.size, Cover.Large)
    }
}
