// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// SilicaListView glides to a new currentIndex in 300 ms, as in Silica, and
// still draws no frames for the size of a highlight that nobody sees.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    property int frames
    Connections {
        target: root.Window.window
        function onFrameSwapped() { ++root.frames }
    }

    Component {
        id: listComponent
        SilicaListView {
            anchors.fill: parent
            model: 60
            delegate: Item {
                property int extra
                width: 540
                height: 100 + extra
            }
        }
    }
    Component {
        id: gridComponent
        SilicaGridView {
            anchors.fill: parent
            model: 200
            cellWidth: 180
            cellHeight: 180
            delegate: Item { width: 180; height: 180 }
        }
    }
    Component { id: highlightComponent; Rectangle { color: "red" } }

    TestCase {
        name: "ListsCurrentIndex"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function test_glides_data() {
            return [{ tag: "list", component: listComponent, index: 30, duration: 300 },
                    { tag: "grid", component: gridComponent, index: 90, duration: 150 }]
        }

        function test_glides(data) {
            var view = createTemporaryObject(data.component, root)
            verify(view)
            compare(view.contentY, 0)
            waitForRendering(root)

            var seen = []
            view.contentYChanged.connect(function() { seen.push(view.contentY) })
            var start = Date.now()
            view.currentIndex = data.index
            compare(view.contentY, 0, "no jump")
            tryVerify(function() { return view.currentItem && view.contentY + view.height
                                          >= view.currentItem.y + view.currentItem.height }, 2000)
            verify(Date.now() - start >= data.duration / 2, "it took " + (Date.now() - start) + " ms")
            verify(seen.length >= 4, "steps: " + seen)
            for (var i = 1; i < seen.length; ++i)
                verify(seen[i] >= seen[i - 1], "one way: " + seen)
            wait(400)
            var end = view.contentY
            compare(end, view.currentItem.y + view.currentItem.height - view.height)
            wait(200)
            compare(view.contentY, end, "at rest")
            compare(view.highlightMoveDuration, data.duration)
        }

        // A list made with an index starts there.
        function test_starts_at_the_index() {
            var view = createTemporaryObject(listComponent, root, { currentIndex: 30 })
            verify(view)
            var at = view.contentY
            verify(at > 0, "at " + at)
            wait(400)
            compare(view.contentY, at)
        }

        // The current item gets 600 px higher: at Qt's 400 px/s the unseen
        // highlight would take a second and a half to follow, with every
        // frame of the window drawn meanwhile.
        function test_unseen_highlight_draws_no_frames() {
            var view = createTemporaryObject(listComponent, root)
            verify(view && view.currentItem)
            wait(300)
            root.frames = 0
            view.currentItem.extra = 600
            wait(1000)
            verify(root.frames > 0, "the change itself is drawn")
            verify(root.frames <= 10, "frames: " + root.frames)
            compare(view.contentY, 0)
        }

        // One that is seen follows at Qt's own speed, as in Silica.
        function test_with_a_highlight() {
            var view = createTemporaryObject(listComponent, root, { highlight: highlightComponent })
            verify(view)
            compare(view.highlightMoveDuration, 300)
            compare(view.highlightResizeDuration, -1)
        }
    }
}
