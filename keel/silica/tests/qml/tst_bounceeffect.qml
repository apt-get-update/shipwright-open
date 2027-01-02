// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A view fades its content as the finger keeps going past its bound, as in
// Silica: from the press point, the first start drag distance past the
// bound is the threshold; at it the effect turns active (until the
// release), BounceEffect.difference is the excess and then counts from a
// baseline moved on by that excess. Mouse and touch alike. Whatever the bounds behaviour,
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
            // As in Silica, the overscroll counts from the press point:
            // d + 21 past it, 21 over the threshold.
            mouseMove(root, 100, 301 + d + 20, 10)
            compare(flick.contentY, 0)
            fuzzyCompare(bounce.difference, 21, 0.5)
            verify(bounce.active)
            mouseRelease(root, 100, 301 + d + 20)
            compare(bounce.difference, 0)
            verify(!bounce.active)
        }

        // As in Silica: at activation the baseline moves on along the drag by
        // the excess, so after a large first step the difference jumps back
        // and reads 0 until the finger has gone that far again.
        function test_large_first_step_jumps() {
            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 300 + d + 30, 10)
            fuzzyCompare(bounce.difference, 30, 0.5)
            mouseMove(root, 100, 300 + d + 40, 10)
            compare(bounce.difference, 0, "10 on, 30 back from the moved baseline")
            verify(bounce.active)
            mouseMove(root, 100, 300 + d + 90, 10)
            fuzzyCompare(bounce.difference, 30, 0.5)
            mouseRelease(root, 100, 300 + d + 90)
            compare(bounce.difference, 0)
        }

        // As in Silica: active holds from activation to the release, also
        // when the finger goes back and the difference is 0.
        function test_active_holds_until_release() {
            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 300 + d, 10)
            verify(bounce.active, "the threshold reached")
            compare(bounce.difference, 0)
            mouseMove(root, 100, 300 + d + 30, 10)
            fuzzyCompare(bounce.difference, 30, 0.5)
            mouseMove(root, 100, 300 + d + 10, 10)
            fuzzyCompare(bounce.difference, 10, 0.5)
            mouseMove(root, 100, 300 + d - 5, 10)
            compare(bounce.difference, 0)
            verify(bounce.active, "still active at 0")
            mouseRelease(root, 100, 300 + d - 5)
            verify(!bounce.active)
        }

        // As in Silica: a press is recorded only while the view is at a
        // bound, so a drag that starts mid-list never bounces, even once it
        // has carried the view to the top.
        function test_drag_from_mid_list_never_bounces() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 3000 })
            v.flick.contentY = 300
            var seen = false
            v.bounce.activeChanged.connect(function() { seen = true })
            mousePress(root, 270, 150)
            for (var y = 170; y <= 750; y += 20)
                mouseMove(root, 270, y, 10)
            compare(v.flick.contentY, 0, "the drag reached the top")
            mouseMove(root, 270, 850, 10)
            mouseRelease(root, 270, 850)
            verify(!seen, "never active")
            compare(v.bounce.difference, 0)
        }

        // As in Silica: a move that takes the view off its bound cancels an
        // active effect (it does not just read 0).
        function test_leaving_the_bound_cancels() {
            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 300 + d + 30, 10)
            verify(bounce.active)
            for (var y = 300 + d + 10; y >= 60; y -= 20)
                mouseMove(root, 100, y, 10)
            verify(flick.contentY > 0, "the drag went into the content")
            verify(!bounce.active, "off the bound: cancelled")
            compare(bounce.difference, 0)
            mouseRelease(root, 100, 60)
            tryCompare(flick, "moving", false)
            flick.contentY = 0
        }

        // A drag that leaves its bound is over for the effect: the next press,
        // at the other end, counts from its own place. It counted from the
        // first one, so a list swiped up and then down again went dim at once,
        // text and pictures, and came back.
        function test_next_press_counts_from_itself() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 1400 })
            var seen = false
            v.bounce.activeChanged.connect(function() { seen = true })
            var t = touchEvent(root)
            function swipe(from, to) {
                t.press(0, root, 270, from).commit()
                for (var i = 1; i <= 8; ++i) {
                    wait(10)
                    t.move(0, root, 270, from + (to - from) * i / 8).commit()
                }
                t.release(0, root, 270, to).commit()
            }
            swipe(800, 300)
            v.flick.cancelFlick()
            v.flick.contentY = 440 // where the throw ends
            verify(v.flick.atYEnd)
            swipe(300, 800)
            verify(!seen, "no pull past an end")
        }

        // The same within one drag: from the top to the bottom end.
        function test_drag_from_end_to_end_never_bounces() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 1160 })
            var seen = false
            v.bounce.activeChanged.connect(function() { seen = true })
            mousePress(root, 270, 800)
            for (var y = 780; y >= 400; y -= 20)
                mouseMove(root, 270, y, 10)
            verify(v.flick.atYEnd, "the drag reached the bottom")
            mouseRelease(root, 270, 400)
            verify(!seen, "never active")
        }

        // As in Silica: only a press inside the view arms the effect.
        function test_press_outside_the_view_does_not_arm() {
            var v = createTemporaryObject(viewComponent, root)
            v.anchors.fill = undefined
            v.width = 540
            v.height = 400
            v.flick.contentHeight = 3000
            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 600) // below the view
            mouseMove(root, 100, 601, 10)
            mouseMove(root, 100, 600 + d + 30, 10)
            mouseRelease(root, 100, 600 + d + 30)
            verify(!v.bounce.active)
            compare(v.bounce.difference, 0)
        }

        // The phone sends touch events: the effect follows them as it does
        // the mouse.
        function test_touch_bounces() {
            var d = Qt.styleHints.startDragDistance
            var t = touchEvent(root)
            t.press(0, root, 100, 300).commit()
            t.move(0, root, 100, 301).commit()
            t.move(0, root, 100, 300 + d).commit()
            verify(bounce.active, "active from touch")
            t.move(0, root, 100, 300 + d + 40).commit()
            fuzzyCompare(bounce.difference, 40, 0.5)
            t.release(0, root, 100, 300 + d + 40).commit()
            compare(bounce.difference, 0)
            verify(!bounce.active)
        }

        // Fine steps: the threshold is met exactly, so there is no jump.
        function drag(view, sx, sy) {
            var d = Qt.styleHints.startDragDistance
            var x = 270, y = 480
            mousePress(root, x, y)
            mouseMove(root, x + sx, y + sy, 10)
            mouseMove(root, x + sx * d, y + sy * d, 10)
            mouseMove(root, x + sx * (d + 20), y + sy * (d + 20), 10)
            mouseMove(root, x + sx * (d + 40), y + sy * (d + 40), 10)
            var difference = view.bounce.difference
            mouseRelease(root, x + sx * (d + 40), y + sy * (d + 40))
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
