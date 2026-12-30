// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Expander (private): the top of its content with a fade and a "more" icon,
// opened by a tap that its children get first.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 960

    property int taps

    Component {
        id: box

        Expander {
            collapsedHeight: 100
            expandedHeight: 300

            Label { objectName: "label"; text: "text" }
            MouseArea {
                objectName: "link"
                width: 100
                height: 50
                onClicked: root.taps++
            }
        }
    }

    Component { id: opened; Expander { open: true; collapsedHeight: 100; expandedHeight: 300 } }
    Component { id: bare; Expander { } }

    SignalSpy { id: clickedSpy; signalName: "clicked" }

    TestCase {
        name: "ClosedExpander"
        when: windowShown

        property var made

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
            root.taps = 0
            made = box.createObject(root)
            verify(made)
            clickedSpy.target = made
            clickedSpy.clear()
        }

        function cleanup() {
            clickedSpy.target = null
            made.destroy()
        }

        function findBy(item, test) {
            for (var i = 0; i < item.resources.length + item.data.length; ++i) {
                var child = item.data[i]
                if (child && test(child))
                    return child
            }
            return null
        }
        function icon() {
            return findBy(made, function(c) { return String(c.source) === "image://theme/icon-lock-more" })
        }
        function ramp() { return findBy(made, function(c) { return c.slope !== undefined }) }

        function test_defaults() {
            var e = bare.createObject(root)
            compare(e.collapsedHeight, 0)
            compare(e.expandedHeight, 0)
            compare(e.horizontalMargin, Theme.horizontalPageMargin)
            compare(e.bottomMargin, 0)
            compare(e.expandOnClick, true)
            compare(e.width, root.width)
            compare(e.expandable, false)
            e.destroy()
        }

        function test_tap_opens_and_closes() {
            compare(made.height, 100)
            mouseClick(made, 300, 80)
            compare(clickedSpy.count, 1)
            compare(made.open, true)
            verify(made.height < 300, "animated")
            tryCompare(made, "height", 300, 1000)
            mouseClick(made, 300, 200)
            compare(made.open, false)
            tryCompare(made, "height", 100, 1000)
            made.expandOnClick = false
            mouseClick(made, 300, 80)
            compare(clickedSpy.count, 3)
            compare(made.open, false)
        }

        function test_children_first() {
            mouseClick(made, 50, 25)
            compare(root.taps, 1)
            compare(clickedSpy.count, 0)
            compare(made.open, false)
            // Usable too when there is nothing to open.
            made.expandedHeight = 100
            compare(made.expandable, false)
            mouseClick(made, 50, 25)
            compare(root.taps, 2)
            mouseClick(made, 300, 80)
            compare(clickedSpy.count, 0)
        }

        // Only opening and closing are animated.
        function test_heights_at_once() {
            made.collapsedHeight = 150
            compare(made.height, 150)
            made.expandedHeight = 120
            compare(made.expandable, false)
            compare(made.height, 150)
            made.expandedHeight = 151
            compare(made.expandable, true)
        }

        function test_open_from_the_start() {
            var e = opened.createObject(root)
            compare(e.height, 300)
            e.open = false
            tryCompare(e, "height", 100)
            e.destroy()
        }

        function test_press_highlights() {
            var label = findChild(made, "label")
            verify(label)
            compare(label.color, Theme.primaryColor)
            mousePress(made, 300, 80)
            compare(made.highlighted, true)
            compare(label.color, Theme.highlightColor)
            compare(icon().highlighted, true)
            mouseMove(made, 300, 200)
            tryCompare(made, "highlighted", false)
            mouseRelease(made, 300, 200)
            compare(label.color, Theme.primaryColor)
            compare(made.open, false)
        }

        function test_more_icon() {
            var more = icon()
            verify(more)
            compare(more.opacity, 1)
            compare(more.x + more.width, made.width - Theme.horizontalPageMargin)
            compare(more.y + more.height, made.height - Theme.paddingSmall)
            made.expandedHeight = 100
            tryCompare(more, "opacity", 0)
        }

        // Flattens with the height, off once open.
        function test_fade() {
            var fade = ramp()
            verify(fade)
            compare(fade.enabled, true)
            compare(fade.offset, 0.5)
            compare(fade.slope, 2)
            made.open = true
            tryVerify(function() { return made.height > 150 })
            fuzzyCompare(fade.slope, 2 * (300 - made.height) / 200, 0.01)
            tryCompare(made, "height", 300)
            compare(fade.enabled, false)
        }

        function test_bottom_margin() {
            made.bottomMargin = 40
            mouseClick(made, 300, 80)
            compare(clickedSpy.count, 0)
            compare(made.height, 100)
            mouseClick(made, 300, 55)
            compare(clickedSpy.count, 1)
        }
    }
}
