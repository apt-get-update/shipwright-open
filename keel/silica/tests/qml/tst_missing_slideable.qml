// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Slideable (Sailfish.Silica.private): the drag that moves the pages, the
// neighbour it opens, the release, the slide's end, setCurrentItem() with
// and without animation, overshoot and the four flows.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 600
    height: 800

    Component {
        id: component
        Slideable {
            width: 400
            height: 600
            switchThreshold: 100
        }
    }
    Component {
        id: pageComponent
        MouseArea {
            width: 400
            height: 600
            visible: false
        }
    }
    Component {
        id: declared
        Slideable {
            width: 400
            height: 600
            property alias first: first
            currentItem: first
            Item { id: first; width: 400; height: 600 }
        }
    }

    SignalSpy { id: visibleSpy; signalName: "visibleChanged" }

    TestCase {
        name: "MissingSlideable"
        when: windowShown

        property var log: []
        property point finger

        function init() {
            failOnWarning(/.?/)
            log = []
        }

        // A view with `count` pages in a row, the one at `index` current.
        function create(flow, count, index) {
            var view = createTemporaryObject(component, root, { "flow": flow })
            verify(view)
            var pages = []
            for (var i = 0; i < count; ++i) {
                var page = createTemporaryObject(pageComponent, view.contentItem, { "objectName": "p" + i })
                verify(page)
                pages.push(page)
            }
            for (i = 0; i < count; ++i) {
                pages[i].Slide.backward = i > 0 ? pages[i - 1] : null
                pages[i].Slide.forward = i < count - 1 ? pages[i + 1] : null
                pages[i].Slide.cleanup.connect(logger("cleanup " + pages[i].objectName))
            }
            view.movementEnded.connect(logger("ended"))
            view.setCurrentItem(pages[index], false)
            compare(view.currentItem, pages[index])
            log = []
            return { "view": view, "pages": pages }
        }
        function logger(text) {
            return function() { log.push(text) }
        }

        // Moves from the middle; the drag begins after 5 mm.
        function press(view) {
            finger = Qt.point(view.width / 2, view.height / 2)
            mousePress(view, finger.x, finger.y)
        }
        function move(view, dx, dy) {
            for (var i = 1; i <= 10; ++i)
                mouseMove(view, finger.x + dx * i / 10, finger.y + dy * i / 10)
            finger = Qt.point(finger.x + dx, finger.y + dy)
        }
        function release(view) {
            mouseRelease(view, finger.x, finger.y)
        }

        function test_defaults() {
            var view = createTemporaryQmlObject("import Sailfish.Silica.private 1.0; Slideable {}", root)
            verify(view)
            compare(view.pan, true)
            compare(view.panning, false)
            compare(view.moving, false)
            compare(view.absoluteProgress, 0)
            compare(view.progress, 0)
            compare(view.overshoot, 0)
            compare(view.flickDuration, 300)
            fuzzyCompare(view.switchThreshold, KeelSilica.Screen.width / 6, 0.01)
            compare(view.flow, Slide.LeftToRight)
            verify(view.contentItem)
            compare(view.pannableParent, view.contentItem)
            verify(view.dragArea)
        }

        function test_declared_page() {
            var view = createTemporaryObject(declared, root)
            verify(view)
            compare(view.first.parent, view.contentItem)
            compare(view.pannableItems.length, 1)
            compare(view.first.Slide.isCurrent, true)
        }

        function test_drag_starts_after_5_mm() {
            var o = create(Slide.LeftToRight, 2, 0)
            var start = KeelSilica.Screen.pixelDensity * 5
            verify(start > 4)
            press(o.view)
            move(o.view, -(start - 3), 0)
            compare(o.view.panning, false)
            move(o.view, -20, 0)
            compare(o.view.panning, true)
            compare(o.view.moving, true)
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        function test_flows_data() {
            return [
                { "tag": "LeftToRight", "flow": Slide.LeftToRight, "axis": "x", "side": 1, "size": 400 },
                { "tag": "RightToLeft", "flow": Slide.RightToLeft, "axis": "x", "side": -1, "size": 400 },
                { "tag": "TopToBottom", "flow": Slide.TopToBottom, "axis": "y", "side": 1, "size": 600 },
                { "tag": "BottomToTop", "flow": Slide.BottomToTop, "axis": "y", "side": -1, "size": 600 } ]
        }
        // Forward past the threshold, then backward again.
        function test_flows(data) {
            var o = create(data.flow, 3, 1)
            var view = o.view, p = o.pages
            var other = data.axis === "x" ? "y" : "x"
            function drag(distance) {
                press(view)
                move(view, data.axis === "x" ? distance : 0, data.axis === "y" ? distance : 0)
            }

            drag(-data.side * 250)
            compare(view.panning, true)
            verify(view.absoluteProgress * data.side < -200)
            compare(p[1][data.axis], view.absoluteProgress)
            compare(view.alternateItem, p[2])
            compare(p[2].visible, true)
            compare(p[2][data.axis], view.absoluteProgress + data.side * data.size)
            compare(p[2][other], 0)
            fuzzyCompare(view.progress, Math.abs(view.absoluteProgress) / data.size, 0.0001)

            // Turned round past the start: the other neighbour opens.
            move(view, data.axis === "x" ? data.side * 400 : 0, data.axis === "y" ? data.side * 350 : 0)
            verify(view.absoluteProgress * data.side > 0)
            compare(view.alternateItem, p[0])
            compare(p[2].visible, false)
            compare(p[0].visible, true)
            compare(p[0][data.axis], view.absoluteProgress - data.side * data.size)
            move(view, data.axis === "x" ? -data.side * 400 : 0, data.axis === "y" ? -data.side * 350 : 0)
            compare(view.alternateItem, p[2])
            compare(p[0].visible, false)

            release(view)
            compare(view.panning, false)
            compare(view.moving, true)
            compare(view.absoluteProgress, 0)
            compare(view.currentItem, p[2])
            compare(view.alternateItem, p[1])
            compare(log, [])
            tryCompare(view, "moving", false)
            compare(p[2][data.axis], 0)
            compare(p[1][data.axis], -data.side * data.size)
            compare(p[1].visible, false)
            compare(view.alternateItem, null)
            compare(p[2].focus, true)
            compare(log, ["cleanup p1", "ended"])
        }

        function test_short_drag_goes_back() {
            var o = create(Slide.LeftToRight, 2, 0)
            press(o.view)
            move(o.view, -90, 0)
            compare(o.view.alternateItem, o.pages[1])
            verify(o.pages[0].x < 0 && o.pages[0].x > -100)
            // However fast it was.
            release(o.view)
            compare(o.view.currentItem, o.pages[0])
            tryCompare(o.view, "moving", false)
            compare(o.pages[0].x, 0)
            compare(o.pages[1].x, 400)
            compare(o.pages[1].visible, false)
            compare(log, ["cleanup p1", "ended"])
        }

        function test_overshoot_at_the_ends() {
            var o = create(Slide.LeftToRight, 2, 0)
            press(o.view)
            move(o.view, 150, 0)
            compare(o.view.panning, true)
            verify(o.view.absoluteProgress > 50)
            compare(o.pages[0].x, 0)
            compare(o.view.alternateItem, null)
            tryCompare(o.view, "overshoot", o.view.absoluteProgress)
            release(o.view)
            tryCompare(o.view, "overshoot", 0)
            tryCompare(o.view, "moving", false)

            o.view.setCurrentItem(o.pages[1], false)
            press(o.view)
            move(o.view, -150, 0)
            compare(o.pages[1].x, 0)
            tryCompare(o.view, "overshoot", -o.view.absoluteProgress)
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        // The only page of an inverted flow: only the pull towards its
        // first side counts.
        function test_overshoot_of_a_single_page_data() {
            return [ { "tag": "LeftToRight", "flow": Slide.LeftToRight },
                     { "tag": "RightToLeft", "flow": Slide.RightToLeft } ]
        }
        function test_overshoot_of_a_single_page(data) {
            var o = create(data.flow, 1, 0)
            press(o.view)
            move(o.view, 150, 0)
            wait(250)
            compare(o.view.overshoot, 0)
            move(o.view, -300, 0)
            tryCompare(o.view, "overshoot", -o.view.absoluteProgress)
            verify(o.view.overshoot > 50)
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        function test_pan_off() {
            var o = create(Slide.LeftToRight, 3, 1)
            o.view.pan = false
            press(o.view)
            move(o.view, -200, 0)
            compare(o.view.panning, false)
            verify(o.view.absoluteProgress < -100)
            compare(o.pages[1].x, 0)
            compare(o.view.alternateItem, null)
            release(o.view)
            compare(o.view.absoluteProgress, 0)
            compare(o.view.moving, false)
            compare(o.view.currentItem, o.pages[1])
        }

        function test_create_adjacent_item() {
            var o = create(Slide.LeftToRight, 1, 0)
            var asked = []
            var made = null
            o.pages[0].Slide.isLast = false
            o.view.createAdjacentItem.connect(function(item, direction) {
                asked.push([item.objectName, direction])
                made = createTemporaryObject(pageComponent, o.view.contentItem, { "objectName": "made" })
                item.Slide.forward = made
                made.Slide.backward = item
            })
            press(o.view)
            move(o.view, 100, 0)
            compare(asked.length, 0)
            move(o.view, -300, 0)
            compare(asked, [["p0", Slide.Forward]])
            compare(o.view.alternateItem, made)
            compare(made.visible, true)
            release(o.view)
            compare(o.view.currentItem, made)
            tryCompare(o.view, "moving", false)
        }

        function test_vertical_range() {
            var o = create(Slide.TopToBottom, 3, 1)
            o.pages[1].height = 300
            o.pages[2].height = 200
            press(o.view)
            move(o.view, 0, -290)
            move(o.view, 0, -290)
            compare(o.pages[1].y, -300)
            compare(o.pages[2].y, 0)
            move(o.view, 0, 1100)
            compare(o.pages[1].y, 200)
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        function test_set_without_animation() {
            var o = create(Slide.LeftToRight, 3, 0)
            o.pages[2].x = 70
            o.pages[2].y = 30
            o.view.setCurrentItem(o.pages[2])
            compare(o.view.currentItem, o.pages[2])
            compare(o.pages[2].x, 0)
            compare(o.pages[2].y, 0)
            compare(o.pages[2].visible, true)
            compare(o.pages[2].focus, true)
            compare(o.pages[0].visible, false)
            compare(o.view.moving, false)
            compare(log, ["cleanup p0"])

            // Not during a drag.
            press(o.view)
            move(o.view, 100, 0)
            o.view.setCurrentItem(o.pages[0], false)
            compare(o.view.currentItem, o.pages[2])
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        // The direction is the way the content moves.
        function test_set_with_animation_data() {
            var rows = []
            var cases = [
                ["none, forward neighbour", undefined, 2, 1], ["none, backward neighbour", undefined, 0, -1],
                ["none, neither", undefined, 3, -1], ["Backward", Slide.Backward, 0, 1],
                ["Forward", Slide.Forward, 2, -1], ["left", "left", 0, 1], ["right", "right", 2, -1]]
            for (var i = 0; i < cases.length; ++i) {
                rows.push({ "tag": cases[i][0], "flow": Slide.LeftToRight, "direction": cases[i][1],
                            "to": cases[i][2], "side": cases[i][3] })
                rows.push({ "tag": cases[i][0] + ", inverted", "flow": Slide.RightToLeft, "direction": cases[i][1],
                            "to": cases[i][2], "side": -cases[i][3] })
            }
            return rows
        }
        function test_set_with_animation(data) {
            var o = create(data.flow, 4, 1)
            var next = o.pages[data.to]
            o.view.setCurrentItem(next, true, data.direction)
            compare(o.view.currentItem, next)
            compare(o.view.alternateItem, o.pages[1])
            compare(o.view.moving, true)
            compare(next.visible, true)
            compare(next.x, data.side * 400)
            tryVerify(function() { return next.x * data.side < 390 })
            fuzzyCompare(o.pages[1].x, next.x - data.side * 400, 1)
            tryCompare(o.view, "moving", false)
            compare(next.x, 0)
            compare(o.pages[1].x, -data.side * 400)
            compare(o.pages[1].visible, false)
            compare(log, ["cleanup p1", "ended"])

            o.view.setCurrentItem(next, true, data.direction)
            compare(o.view.moving, false)
        }

        // From code the slide starts and ends slowly, after a drag it only
        // ends slowly; both take flickDuration.
        function test_easing() {
            var o = create(Slide.LeftToRight, 2, 0)
            var slide = null
            for (var i = 0; i < o.view.resources.length; ++i) {
                if (o.view.resources[i].animations !== undefined)
                    slide = o.view.resources[i]
            }
            verify(slide, "the slide's animation")
            compare(slide.animations.length, 2)
            function check(type) {
                for (var i = 0; i < 2; ++i) {
                    compare(slide.animations[i].easing.type, type)
                    compare(slide.animations[i].duration, 300)
                }
            }
            o.view.setCurrentItem(o.pages[1], true)
            check(Easing.InOutQuad)
            tryCompare(o.view, "moving", false)
            press(o.view)
            move(o.view, 200, 0)
            release(o.view)
            compare(o.view.currentItem, o.pages[0])
            check(Easing.OutQuad)
            tryCompare(o.view, "moving", false)
        }

        function test_waits_for_the_slide() {
            var o = create(Slide.LeftToRight, 4, 0)
            o.view.setCurrentItem(o.pages[1], true)
            o.view.setCurrentItem(o.pages[3], true)
            o.view.setCurrentItem(o.pages[2], true)
            compare(o.view.currentItem, o.pages[1])
            tryCompare(o.view, "currentItem", o.pages[2])
            compare(o.view.moving, true)
            tryCompare(o.view, "moving", false)
            compare(o.view.currentItem, o.pages[2])
            compare(log, ["cleanup p0", "ended", "cleanup p1", "ended"])
        }

        // A drag stops the slide; the page that waits goes on waiting, and
        // is dropped when the drag changes the page.
        function test_drag_during_a_slide_data() {
            return [ { "tag": "back", "distance": 60, "current": 3 },
                     { "tag": "to the next page", "distance": -250, "current": 2 } ]
        }
        function test_drag_during_a_slide(data) {
            var o = create(Slide.LeftToRight, 4, 0)
            o.view.flickDuration = 1000
            o.view.setCurrentItem(o.pages[1], true)
            o.view.setCurrentItem(o.pages[3], true)
            press(o.view)
            move(o.view, data.distance, 0)
            compare(o.view.panning, true)
            compare(log, ["cleanup p0", "ended"])
            compare(o.view.currentItem, o.pages[1])
            compare(o.pages[1].x, o.view.absoluteProgress)
            // The page under the finger, which was leaving.
            tryCompare(o.pages[0], "visible", data.distance > 0)
            o.view.flickDuration = 50
            release(o.view)
            tryCompare(o.view, "moving", false)
            compare(o.view.currentItem, o.pages[data.current])
            compare(o.pages[data.current].x, 0)
        }

        function test_same_page_on_both_sides() {
            var o = create(Slide.LeftToRight, 2, 0)
            o.pages[0].Slide.backward = o.pages[1]
            press(o.view)
            move(o.view, -100, 0)
            compare(o.pages[1].x, o.pages[0].x + 400)
            visibleSpy.target = o.pages[1]
            visibleSpy.clear()
            move(o.view, 200, 0)
            compare(o.view.alternateItem, o.pages[1])
            compare(o.pages[1].visible, true)
            compare(visibleSpy.count, 0, "not hidden in between either")
            compare(o.pages[1].x, o.pages[0].x - 400)
            release(o.view)
            tryCompare(o.view, "moving", false)
        }

        function test_touch() {
            var o = create(Slide.LeftToRight, 2, 0)
            var touch = touchEvent(o.pages[0])
            touch.press(0, o.pages[0], 300, 300).commit()
            for (var x = 280; x >= 60; x -= 20) {
                touch.move(0, o.view, x, 300).commit()
                wait(20)
            }
            compare(o.view.panning, true)
            touch.release(0, o.view, 60, 300).commit()
            compare(o.view.currentItem, o.pages[1])
            tryCompare(o.view, "moving", false)
            compare(o.pages[1].x, 0)
        }
    }
}
