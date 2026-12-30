// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// DragDetectorItem (Sailfish.Silica.private): a drag its flickable cannot
// scroll sets the axis' flag, from its own events, a child's and a finger's.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 400

    // What the detector reads from a flickable.
    component Edges: Item {
        property bool atXBeginning
        property bool atXEnd
        property bool atYBeginning
        property bool atYEnd
    }

    Component {
        id: component
        DragDetectorItem {
            id: detector
            property alias edges: edges
            property alias child: child
            width: 400
            height: 400
            flickable: edges
            Edges { id: edges }
            MouseArea {
                id: child
                property int presses
                property int moves
                property int releases
                width: 400
                height: 200
                onPressed: ++presses
                onPositionChanged: ++moves
                onReleased: ++releases
            }
        }
    }
    SignalSpy { id: horizontalSpy; signalName: "horizontalDragUnusedChanged" }
    SignalSpy { id: verticalSpy; signalName: "verticalDragUnusedChanged" }
    SignalSpy { id: flickableSpy; signalName: "flickableChanged" }

    TestCase {
        name: "MissingDragDetector"
        when: windowShown

        readonly property int threshold: Qt.styleHints.startDragDistance

        function init() {
            failOnWarning(/.?/)
        }

        function create(edges) {
            var item = createTemporaryObject(component, root)
            verify(item)
            for (var edge in edges)
                item.edges[edge] = edges[edge]
            compare(item.horizontalDragUnused, false)
            compare(item.verticalDragUnused, false)
            horizontalSpy.target = item
            verticalSpy.target = item
            horizontalSpy.clear()
            verticalSpy.clear()
            return item
        }

        function test_flickable() {
            var item = create({})
            compare(item.flickable, item.edges)
            flickableSpy.target = item
            flickableSpy.clear()
            item.flickable = item.edges
            compare(flickableSpy.count, 0)
            item.flickable = null
            compare(flickableSpy.count, 1)
        }

        // y 300: the detector's own events; y 100: a child's.
        function test_edges_data() {
            var rows = []
            var edges = [["atXBeginning", 1, 0], ["atXEnd", -1, 0], ["atYBeginning", 0, 1], ["atYEnd", 0, -1]]
            for (var i = 0; i < edges.length; ++i) {
                rows.push({ "tag": edges[i][0] + ", own", "edge": edges[i][0], "dx": edges[i][1], "dy": edges[i][2], "y": 300 })
                rows.push({ "tag": edges[i][0] + ", child", "edge": edges[i][0], "dx": edges[i][1], "dy": edges[i][2], "y": 100 })
            }
            return rows
        }
        function test_edges(data) {
            var edges = {}
            edges[data.edge] = true
            var item = create(edges)
            var flag = data.dx !== 0 ? "horizontalDragUnused" : "verticalDragUnused"
            var other = data.dx !== 0 ? "verticalDragUnused" : "horizontalDragUnused"
            function at(d) {
                mouseMove(item, 200 + data.dx * d, data.y + data.dy * d)
            }
            mousePress(item, 200, data.y)
            at(threshold)
            compare(item[flag], false, "not further than the distance")
            at(threshold + 1)
            compare(item[flag], true)
            compare(item[other], false)
            // It stays set, whatever the drag does next.
            at(0)
            compare(item[flag], true)
            mouseRelease(item, 200, data.y)
            compare(item[flag], false)

            // The other way, and with the edge out of reach.
            mousePress(item, 200, data.y)
            at(-3 * threshold)
            compare(item[flag], false)
            item.edges[data.edge] = false
            at(3 * threshold)
            compare(item[flag], false)
            mouseRelease(item, 200, data.y)
            compare(data.dx !== 0 ? horizontalSpy.count : verticalSpy.count, 2)
            compare(data.dx !== 0 ? verticalSpy.count : horizontalSpy.count, 0)
        }

        function test_both_axes() {
            var item = create({ "atXBeginning": true, "atYEnd": true })
            mousePress(item, 200, 300)
            mouseMove(item, 200 + 2 * threshold, 300 - 2 * threshold)
            compare(item.horizontalDragUnused, true)
            compare(item.verticalDragUnused, true)
            item.reset()
            compare(item.horizontalDragUnused, false)
            compare(item.verticalDragUnused, false)
            mouseRelease(item, 200, 300)
        }

        function test_takes_nothing_from_a_child() {
            var item = create({ "atXBeginning": true })
            mousePress(item, 200, 100)
            mouseMove(item, 300, 100)
            compare(item.horizontalDragUnused, true)
            mouseRelease(item, 300, 100)
            compare(item.child.presses, 1)
            verify(item.child.moves > 0)
            compare(item.child.releases, 1)
        }

        function test_no_flickable() {
            var item = create({ "atXBeginning": true })
            item.flickable = null
            mousePress(item, 200, 300)
            mouseMove(item, 300, 300)
            compare(item.horizontalDragUnused, false)
            mouseRelease(item, 300, 300)
        }

        // An item that keeps the pointer (a view that scrolls).
        function test_kept_pointer() {
            var item = create({ "atXBeginning": true })
            item.child.preventStealing = true
            mousePress(item, 200, 100)
            mouseMove(item, 300, 100)
            compare(item.horizontalDragUnused, false)
            mouseRelease(item, 300, 100)
        }

        function test_lost_pointer() {
            var item = create({ "atXBeginning": true })
            mousePress(item, 200, 300)
            mouseMove(item, 300, 300)
            compare(item.horizontalDragUnused, true)
            item.enabled = false
            compare(item.horizontalDragUnused, false)
            mouseRelease(item, 300, 300)
        }

        function test_finger() {
            var item = create({ "atXBeginning": true })
            var touch = touchEvent(item)
            touch.press(0, item, 100, 100).commit()
            for (var x = 110; x <= 240; x += 10) {
                touch.move(0, item, x, 100).commit()
                wait(20)
            }
            compare(item.horizontalDragUnused, true)
            touch.release(0, item, 240, 100).commit()
            tryCompare(item, "horizontalDragUnused", false)
        }

        // On a page turned to landscape the axes are the page's.
        function test_turned() {
            var item = create({ "atXBeginning": true })
            item.rotation = 90
            mousePress(root, 200, 200)
            mouseMove(root, 200, 200 + 3 * threshold)
            compare(item.horizontalDragUnused, true)
            compare(item.verticalDragUnused, false)
            mouseRelease(root, 200, 200 + 3 * threshold)
        }
    }
}
