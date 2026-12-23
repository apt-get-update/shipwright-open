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
//    the mouse Qt Quick makes from a single touch point, also when the
//    target takes touch itself; a two-point touch gives no mouse, and the
//    touch events themselves reach no filter.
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
            t.move(0, outside, 100 + threshold / 2, 50).commit()
            t.move(0, outside, 101 + threshold, 50).commit()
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

        function test_movesAfterAStealTouch() {
            var t = touchEvent(pressArea)
            t.press(0, pressArea, 100, 150).commit()
            var y = 150
            for (var i = 0; i < 12 && pressArea.pressed; ++i) {
                y -= 4
                t.move(0, pressArea, 100, y).commit()
            }
            verify(!pressArea.pressed)
            verify(flick.moving || flick.dragging)
            verify(!pressArea.DragFilter.canceled)
            for (var j = 0; j < 40; ++j) {
                y -= 4
                t.move(0, pressArea, 100, y).commit()
            }
            verify(150 - y > threshold)
            verify(pressArea.DragFilter.canceled)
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
            t.move(0, innerArea, 170 - threshold / 2, 100).commit()
            t.move(0, innerArea, 169 - threshold, 100).commit()
            verify(innerArea.DragFilter.canceled)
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
            t.move(0, touchArea, 170 + threshold / 2, 40).commit()
            t.move(0, touchArea, 171 + threshold, 40).commit()
            verify(touchArea.DragFilter.canceled)
            t.release(0, touchArea, 171 + threshold, 40).commit()
            verify(!touchArea.DragFilter.canceled)
        }

        // Two points: no mouse is made and the touch events are not
        // forwarded, so the filter sees no move.
        function test_twoPointTouchReachesNoFilter() {
            var t = touchEvent(touchArea)
            t.press(0, touchArea, 120, 40).press(1, touchArea, 220, 40).commit()
            verify(touchArea.begun)
            t.move(0, touchArea, 120 + threshold / 2, 40).move(1, touchArea, 220 + threshold / 2, 40).commit()
            t.move(0, touchArea, 121 + threshold, 40).move(1, touchArea, 221 + threshold, 40).commit()
            verify(!touchArea.DragFilter.canceled)
            t.release(0, touchArea, 121 + threshold, 40).release(1, touchArea, 221 + threshold, 40).commit()
        }
    }
}
