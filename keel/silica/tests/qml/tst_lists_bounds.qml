// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Letting go after a pull past a list's end: the dimmed content fades back
// from where it was, as in Silica, with no bright frame before the fade.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Component {
        id: flickableComponent
        SilicaFlickable {
            anchors.fill: parent
            contentHeight: 3000
        }
    }
    Component {
        id: listComponent
        SilicaListView {
            anchors.fill: parent
            model: 50
            delegate: Item { width: 540; height: 100 }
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

    TestCase {
        name: "ListsBounds"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function test_fades_back_from_where_it_was_data() {
            return [{ tag: "flickable", component: flickableComponent },
                    { tag: "list", component: listComponent },
                    { tag: "grid", component: gridComponent }]
        }

        function test_fades_back_from_where_it_was(data) {
            var view = createTemporaryObject(data.component, root)
            verify(view)
            var content = view.contentItem
            compare(content.opacity, 1)

            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 300 + d + 1, 10)
            // Far enough for the dimming to be strong.
            for (var y = 310 + d; y <= 900; y += 10)
                mouseMove(root, 100, y)
            var dimmed = content.opacity
            verify(dimmed < 0.8, "dimmed: " + dimmed)

            var seen = []
            content.opacityChanged.connect(function() { seen.push(content.opacity) })
            mouseRelease(root, 100, 900)
            fuzzyCompare(content.opacity, dimmed, 0.1, "still dimmed right after the release")
            tryCompare(content, "opacity", 1)
            verify(seen.length > 1, "it fades: " + seen)
            for (var i = 1; i < seen.length; ++i)
                verify(seen[i] >= seen[i - 1], "never brighter and then dimmer: " + seen)
            verify(seen[0] < dimmed + 0.2, "from where it was: " + dimmed + ", then " + seen)

            // The next pull dims it again.
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 300 + d + 1, 10)
            for (y = 310 + d; y <= 900; y += 10)
                mouseMove(root, 100, y)
            fuzzyCompare(content.opacity, dimmed, 0.05)
            mouseRelease(root, 100, 900)
            tryCompare(content, "opacity", 1)
        }
    }
}
