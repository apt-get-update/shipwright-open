// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Window (Sailfish.Silica.private), the ApplicationWindow's root item, as
// Silica's C++ has it: it filters its children's mouse events and hands
// press, move and release to the filters in its list (DragFilter's
// begin() joins it), so a DragFilter
//  - sits on the enclosing window item: outside one it does nothing;
//  - still sees the moves after a Flickable took the press, with the mouse
//    and with a finger (Qt Quick makes the mouse from the touch for the
//    window item, which takes no touch);
//  - the window item never consumes an event;
//  - with nested window items the nearest one owns the DragFilter (its
//    edges are the ones tested, and it forwards the moves);
//  - the window item takes no touch: a finger reaches the filter only as
//    the mouse Qt Quick makes from a touch point, also when the target
//    takes touch itself. With two points on a MouseArea the first point is
//    the mouse; on a target that takes touch, each point that moves makes
//    one. The touch events themselves reach no filter.
// Qt Quick holds a touch move back (touch compression) and delivers it with
// the next frame, or before the next press/release: so every touch move
// here waits for a frame (moveTouch), and a cancel that a move makes is
// awaited with tryCompare.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 1400

    Private.Window {
        id: windowItem
        width: 540
        height: 700

        Flickable {
            id: flick
            anchors.fill: parent
            contentHeight: 3000
            // A press area that keeps its filter after the steal (it does
            // not call end() on canceled), so the moves the Flickable takes
            // are the only ones left to see.
            MouseArea {
                id: pressArea
                y: 200
                width: parent.width
                height: 200
                property int clicks
                onPressed: function(mouse) { pressArea.DragFilter.begin(mouse.x, mouse.y) }
                onClicked: clicks++
            }
        }
    }

    // Outside any window item.
    MouseArea {
        id: outside
        y: 760
        width: 540
        height: 150
        onPressed: function(mouse) { outside.DragFilter.begin(mouse.x, mouse.y) }
    }

    // Nested window items: the inner one is the nearest for innerArea.
    Private.Window {
        id: outerWindow
        y: 960
        width: 540
        height: 400

        Private.Window {
            id: innerWindow
            x: 100
            y: 100
            width: 340
            height: 200
            MouseArea {
                id: innerArea
                anchors.fill: parent
                DragFilter.screenMargin: 30
                onPressed: function(mouse) { innerArea.DragFilter.begin(mouse.x, mouse.y) }
            }
        }

        // A target that takes touch itself.
        MultiPointTouchArea {
            id: touchArea
            property bool begun
            x: 100
            y: 310
            width: 340
            height: 80
            mouseEnabled: false
            maximumTouchPoints: 2
            onPressed: function(points) {
                if (!touchArea.begun && points.length > 0) {
                    touchArea.begun = true
                    touchArea.DragFilter.begin(points[0].x, points[0].y)
                }
            }
        }
    }

    TestCase {
        name: "WindowItem"
        when: windowShown

        property int threshold: 2 * Qt.styleHints.startDragDistance

        function cleanup() {
            pressArea.DragFilter.end()
            outside.DragFilter.end()
            flick.cancelFlick()
            flick.contentY = 0
            pressArea.clicks = 0
            innerArea.DragFilter.end()
            touchArea.DragFilter.end()
            touchArea.begun = false
        }

        // A touch move, then a frame: Qt Quick delivers a held-back
        // (compressed) touch move with the next frame.
        function moveTouch(t) {
            t.commit()
            wait(20)
        }

        function test_noWindowItemNoFilter() {
            mousePress(outside, 100, 50)
            mouseMove(outside, 100 + threshold / 2, 50)
            mouseMove(outside, 101 + threshold, 50)
            verify(!outside.DragFilter.canceled)
            mouseRelease(outside, 101 + threshold, 50)
        }

        function test_noWindowItemNoFilterTouch() {
            var t = touchEvent(outside)
            t.press(0, outside, 100, 50).commit()
            moveTouch(t.move(0, outside, 100 + threshold / 2, 50))
            moveTouch(t.move(0, outside, 101 + threshold, 50))
            wait(50)
            verify(!outside.DragFilter.canceled)
            t.release(0, outside, 101 + threshold, 50).commit()
        }

        function test_moveInsideTheWindowItemCancels() {
            mousePress(pressArea, 100, 100)
            mouseMove(pressArea, 100 + threshold / 2, 100)
            mouseMove(pressArea, 101 + threshold, 100)
            verify(pressArea.DragFilter.canceled)
            mouseRelease(pressArea, 101 + threshold, 100)
            verify(!pressArea.DragFilter.canceled)
            compare(pressArea.clicks, 0)
        }

        // The window item consumes nothing: a tap still clicks.
        function test_tapClicks() {
            mouseClick(pressArea, 100, 100)
            compare(pressArea.clicks, 1)
            var t = touchEvent(pressArea)
            t.press(0, pressArea, 100, 100).commit()
            t.release(0, pressArea, 100, 100).commit()
            compare(pressArea.clicks, 2)
        }

        // The Flickable steals the press: the MouseArea is no longer the
        // grabber, but the window item still sees the moves.
        function test_movesAfterAStealMouse() {
            mousePress(pressArea, 100, 150)
            var y = 150
            for (var i = 0; i < 12 && pressArea.pressed; ++i) {
                y -= 4
                mouseMove(pressArea, 100, y)
            }
            verify(!pressArea.pressed)
            verify(flick.moving || flick.dragging)
            verify(!pressArea.DragFilter.canceled)
            for (var j = 0; j < 40; ++j) {
                y -= 4
                mouseMove(pressArea, 100, y)
            }
            verify(150 - y > threshold)
            verify(pressArea.DragFilter.canceled)
            mouseRelease(pressArea, 100, y)
        }

        // Every step waits until the MouseArea has the move (or lost the
        // press), so the filter has seen no more than the Flickable took.
        function test_movesAfterAStealTouch() {
            var t = touchEvent(pressArea)
            t.press(0, pressArea, 100, 150).commit()
            var y = 150
            for (var i = 0; i < 12 && pressArea.pressed; ++i) {
                y -= 4
                moveTouch(t.move(0, pressArea, 100, y))
                tryVerify(function() { return !pressArea.pressed || pressArea.mouseY === y })
            }
            verify(!pressArea.pressed)
            verify(flick.moving || flick.dragging)
            verify(!pressArea.DragFilter.canceled)
            for (var j = 0; j < 40; ++j) {
                y -= 4
                moveTouch(t.move(0, pressArea, 100, y))
            }
            verify(150 - y > threshold)
            tryCompare(pressArea.DragFilter, "canceled", true)
            t.release(0, pressArea, 100, y).commit()
            verify(!pressArea.DragFilter.canceled)
        }

        // --- nested window items: the nearest one owns the filter ---------
        // 10 px from the inner window's left edge, 110 px from the outer's.
        function test_nearestWindowItemsEdges() {
            mousePress(innerArea, 10, 100)
            verify(innerArea.DragFilter.canceled)
            mouseRelease(innerArea, 10, 100)
            verify(!innerArea.DragFilter.canceled)
        }

        function test_nearestWindowItemForwardsTheMoves() {
            mousePress(innerArea, 170, 100)
            verify(!innerArea.DragFilter.canceled)
            mouseMove(innerArea, 170 - threshold / 2, 100)
            mouseMove(innerArea, 169 - threshold, 100)
            verify(innerArea.DragFilter.canceled)
            mouseRelease(innerArea, 169 - threshold, 100)
            verify(!innerArea.DragFilter.canceled)
        }

        function test_nestedTouch() {
            var t = touchEvent(innerArea)
            t.press(0, innerArea, 170, 100).commit()
            moveTouch(t.move(0, innerArea, 170 - threshold / 2, 100))
            verify(!innerArea.DragFilter.canceled)
            moveTouch(t.move(0, innerArea, 169 - threshold, 100))
            tryCompare(innerArea.DragFilter, "canceled", true)
            t.release(0, innerArea, 169 - threshold, 100).commit()
            verify(!innerArea.DragFilter.canceled)
        }

        // --- touch: only the mouse made from it reaches the filter --------
        // One point on a target that takes touch: the window item is offered
        // the mouse made from it, so the moves cancel and the release ends.
        function test_touchTargetSinglePointCancels() {
            var t = touchEvent(touchArea)
            t.press(0, touchArea, 170, 40).commit()
            verify(touchArea.begun)
            verify(!touchArea.DragFilter.canceled)
            moveTouch(t.move(0, touchArea, 170 + threshold / 2, 40))
            verify(!touchArea.DragFilter.canceled)
            moveTouch(t.move(0, touchArea, 171 + threshold, 40))
            tryCompare(touchArea.DragFilter, "canceled", true)
            t.release(0, touchArea, 171 + threshold, 40).commit()
            verify(!touchArea.DragFilter.canceled)
        }

        // Two points, two cases (Qt 6's mouse made from touch, for a window
        // item that takes no touch; the touch events reach no filter).
        // On a MouseArea (it takes no touch) the first point is the mouse
        // for the whole touch: the second point's moves reach no filter.
        function test_twoPointTouchOnAMouseAreaOnlyTheFirstPoint() {
            var t = touchEvent(innerArea)
            t.press(0, innerArea, 100, 100).press(1, innerArea, 200, 100).commit()
            verify(innerArea.pressed)
            moveTouch(t.move(1, innerArea, 200 + threshold / 2, 100))
            moveTouch(t.move(1, innerArea, 201 + threshold, 100))
            moveTouch(t.move(1, innerArea, 211 + threshold, 100))
            wait(50)
            verify(!innerArea.DragFilter.canceled)
            moveTouch(t.move(0, innerArea, 101 + threshold, 100))
            tryCompare(innerArea.DragFilter, "canceled", true)
            t.release(0, innerArea, 101 + threshold, 100).release(1, innerArea, 211 + threshold, 100).commit()
            verify(!innerArea.DragFilter.canceled)
        }

        // On a target that takes touch no point stays the mouse: Qt 6 offers
        // the window item a mouse made from each point that moves, at that
        // point's position. So the second finger alone (100 px from the
        // first's press) cancels.
        function test_twoPointTouchOnATouchTargetTheMovedPoint() {
            var t = touchEvent(touchArea)
            t.press(0, touchArea, 120, 40).press(1, touchArea, 220, 40).commit()
            verify(touchArea.begun)
            verify(!touchArea.DragFilter.canceled)
            moveTouch(t.move(1, touchArea, 221, 40))
            tryCompare(touchArea.DragFilter, "canceled", true)
            t.release(0, touchArea, 120, 40).release(1, touchArea, 221, 40).commit()
            verify(!touchArea.DragFilter.canceled)
        }
    }
}
