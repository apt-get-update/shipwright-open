// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A view fades its content as the finger keeps going past its bound, as in
// Silica: the first start drag distance past it is the threshold,
// BounceEffect.difference counts from there. Whatever the bounds behaviour,
// an axis bounces when the view flicks along it or its content size differs
// from the view's; content that fits bounces only towards a pulley menu that
// is there (pull-down at the top, push-up at the bottom); a view wider than
// itself bounces sideways too. Only a visible, enabled, interactive view
// bounces.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: 3000
        boundsBehavior: Flickable.StopAtBounds
    }

    Private.BounceEffect {
        id: bounce
        flickable: flick
    }

    Component {
        id: viewComponent
        Item {
            property alias flick: f
            property alias bounce: b
            anchors.fill: parent
            Flickable {
                id: f
                anchors.fill: parent
                boundsBehavior: Flickable.StopAtBounds
                property Item pullDownMenu
                property Item pushUpMenu
            }
            Private.BounceEffect { id: b; flickable: f }
        }
    }

    TestCase {
        name: "BounceEffect"
        when: windowShown

        function test_difference_past_the_drag_distance() {
            var d = Qt.styleHints.startDragDistance
            verify(d > 2)
            compare(flick.contentY, 0)
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 301 + d - 2, 10)
            compare(bounce.difference, 0, "within the drag distance")
            verify(!bounce.active)
            mouseMove(root, 100, 301 + d + 20, 10)
            compare(flick.contentY, 0)
            fuzzyCompare(bounce.difference, 20, 0.5)
            verify(bounce.active)
            mouseRelease(root, 100, 301 + d + 20)
            compare(bounce.difference, 0)
        }

        function drag(view, sx, sy) {
            var d = Qt.styleHints.startDragDistance
            var x = 270, y = 480
            mousePress(root, x, y)
            mouseMove(root, x + sx, y + sy, 10)
            mouseMove(root, x + sx * (1 + d + 20), y + sy * (1 + d + 20), 10)
            mouseMove(root, x + sx * (1 + d + 40), y + sy * (1 + d + 40), 10)
            var difference = view.bounce.difference
            mouseRelease(root, x + sx * (1 + d + 40), y + sy * (1 + d + 40))
            return difference
        }

        function pullDown(view) { return drag(view, 0, 1) }
        function pushUp(view) { return drag(view, 0, -1) }

        function test_long_content_still_bounces() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 3000 })
            fuzzyCompare(pullDown(v), 40, 0.5)
        }

        // As in Silica, an axis the view does not flick along still bounces
        // when its content size differs from the view's; not when equal.
        function test_horizontal_view_bounces_vertically_by_content_size() {
            var v = createTemporaryObject(viewComponent, root,
                                          { "flick.contentHeight": 3000, "flick.contentWidth": 3000,
                                            "flick.flickableDirection": Flickable.HorizontalFlick })
            fuzzyCompare(pullDown(v), 40, 0.5)
            v.flick.contentHeight = v.flick.height
            compare(pullDown(v), 0)
            verify(!v.bounce.active)
        }

        function test_drag_over_bounds_bounces() {
            var v = createTemporaryObject(viewComponent, root,
                                          { "flick.contentHeight": 3000,
                                            "flick.boundsBehavior": Flickable.DragOverBounds })
            fuzzyCompare(pullDown(v), 40, 0.5)
        }

        function test_short_content_bounces_towards_its_menus_only() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 500 })
            var menu = createTemporaryQmlObject("import QtQuick 2.0; Item { enabled: false; visible: false }", root)
            v.flick.pullDownMenu = menu
            fuzzyCompare(pullDown(v), 40, 0.5, "a pull-down menu, existence only")
            compare(pushUp(v), 0, "no push-up menu")
            v.flick.pullDownMenu = null
            v.flick.pushUpMenu = menu
            compare(pullDown(v), 0, "no pull-down menu")
            fuzzyCompare(pushUp(v), 40, 0.5, "a push-up menu")
        }

        function test_content_the_size_of_the_view() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 960 })
            v.flick.pullDownMenu = createTemporaryQmlObject("import QtQuick 2.0; Item {}", root)
            compare(pullDown(v), 0)
            v.flick.flickableDirection = Flickable.VerticalFlick
            fuzzyCompare(pullDown(v), 40, 0.5, "the view flicks vertically")
        }

        function test_horizontal_bounce() {
            var v = createTemporaryObject(viewComponent, root,
                                          { "flick.contentWidth": 3000,
                                            "flick.flickableDirection": Flickable.HorizontalFlick })
            fuzzyCompare(drag(v, 1, 0), 40, 0.5, "at the left end, dragged right")
            compare(drag(v, -1, 0), 0, "into the content")
            tryCompare(v.flick, "moving", false)
            v.flick.contentX = 3000 - v.flick.width
            fuzzyCompare(drag(v, -1, 0), 40, 0.5, "at the right end, dragged left")
            v.flick.contentWidth = v.flick.width
            v.flick.contentX = 0
            compare(drag(v, 1, 0), 0, "content that fits does not bounce sideways")
        }

        function test_view_that_stops_being_interactive_cancels() {
            var d = Qt.styleHints.startDragDistance
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 3000 })
            mousePress(root, 270, 300)
            mouseMove(root, 270, 301, 10)
            mouseMove(root, 270, 301 + d + 40, 10)
            verify(v.bounce.active)
            v.flick.interactive = false
            compare(v.bounce.difference, 0)
            verify(!v.bounce.active)
            mouseMove(root, 270, 301 + d + 60, 10)
            compare(v.bounce.difference, 0, "not while it is not interactive")
            mouseRelease(root, 270, 301 + d + 60)
            v.flick.interactive = true
            v.flick.enabled = false
            compare(pullDown(v), 0, "a disabled view")
            v.flick.enabled = true
            v.flick.visible = false
            compare(pullDown(v), 0, "a hidden view")
            v.flick.visible = true
            fuzzyCompare(pullDown(v), 40, 0.5)
        }

        function test_content_that_fits_does_not_bounce() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 500 })
            compare(pullDown(v), 0)
            v.flick.flickableDirection = Flickable.VerticalFlick
            compare(pullDown(v), 0)
        }
    }
}
