// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// DragFilter, as Silica's C++ has it:
//  - a press or a release within screenMargin of any of the four edges of
//    the window (not of the item) cancels;
//  - a move further than 2 x startDragDistance along `orientations`
//    cancels; a single orientation follows the screen when the window is
//    rotated by 90 or 270 degrees;
//  - on release a canceled item that still has the mouse lets go of it (no
//    click), then `canceled` clears;
//  - cancelClick() lets go of the mouse without setting `canceled`.
// The filter sits on the enclosing window item (Private.Window, the
// ApplicationWindow's root), whose edges are the ones tested.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0
import Sailfish.Silica.private 1.0 as Private

Private.Window {
    id: root
    width: 540
    height: 960

    // Rows of the full window width: one under the top edge, one in the
    // middle, one over the bottom edge.
    BackgroundItem { id: top; y: 0; height: 100; _screenMargin: 30 }
    BackgroundItem { id: middle; y: 400; height: 100; _screenMargin: 30 }
    BackgroundItem { id: bottom; y: 860; height: 100; _screenMargin: 30 }

    // A window item turned by 90 degrees (the ApplicationWindow's role).
    Private.Window {
        id: rotated
        property real screenRotation: 90
        width: 540
        height: 300
        y: 520
        BackgroundItem {
            id: rotatedRow
            y: 100
            height: 100
            _screenMargin: 0
            DragFilter.orientations: Qt.Vertical
        }
    }

    ListItem {
        id: row
        y: 250
        menu: ContextMenu { id: menu; MenuItem { text: "A" } }
    }

    SignalSpy { id: clicks; signalName: "clicked" }
    SignalSpy { id: canceledChanges; signalName: "canceledChanged" }

    TestCase {
        name: "DragFilter"
        when: windowShown

        property int threshold: 2 * Qt.styleHints.startDragDistance

        function watch(item) {
            clicks.clear()
            clicks.target = item
            canceledChanges.clear()
            canceledChanges.target = item.DragFilter
        }

        function cleanup() {
            middle.DragFilter.orientations = Qt.Horizontal | Qt.Vertical
        }

        // Press, report `canceled`, release where pressed.
        function pressAt(item, x, y) {
            mousePress(item, x, y)
            var c = item.DragFilter.canceled
            mouseRelease(item, x, y)
            return c
        }

        // --- edge test: the window's four edges, at press ------------------
        function test_pressAwayFromTheEdges() { verify(!pressAt(middle, 270, 50)) }
        function test_pressNearTheRowsOwnTopAndBottom() {
            verify(!pressAt(middle, 270, 5))
            verify(!pressAt(middle, 270, 95))
        }
        function test_pressAtTheLeftEdge() { verify(pressAt(middle, 10, 50)) }
        function test_pressAtTheRightEdge() { verify(pressAt(middle, 530, 50)) }
        function test_pressAtTheTopEdge() { verify(pressAt(top, 270, 10)) }
        function test_pressAtTheBottomEdge() { verify(pressAt(bottom, 270, 90)) }
        function test_pressJustInsideTheMargin() {
            verify(!pressAt(top, 270, 31))
            verify(!pressAt(middle, 31, 50))
        }

        // A press at an edge: no click, `canceled` cleared on release.
        function test_edgePressDoesNotClick() {
            watch(top)
            mouseClick(top, 270, 10)
            compare(clicks.count, 0)
            verify(!top.DragFilter.canceled)
            compare(canceledChanges.count, 2)
        }

        // --- edge test at release ----------------------------------------
        function test_releaseAtTheEdgeCancels() {
            middle.DragFilter.orientations = Qt.Vertical
            watch(middle)
            mousePress(middle, 60, 50)
            mouseMove(middle, 40, 50)
            mouseMove(middle, 20, 50)
            verify(!middle.DragFilter.canceled)
            mouseRelease(middle, 20, 50)
            compare(clicks.count, 0)
            compare(canceledChanges.count, 2) // set at release, cleared by end()
            verify(!middle.DragFilter.canceled)
        }

        // --- move threshold ----------------------------------------------
        function test_moveUpToTheThresholdStillClicks() {
            watch(middle)
            mousePress(middle, 270, 50)
            mouseMove(middle, 270 + threshold / 2, 50)
            mouseMove(middle, 270 + threshold, 50)
            verify(!middle.DragFilter.canceled)
            mouseRelease(middle, 270 + threshold, 50)
            compare(clicks.count, 1)
        }

        function test_movePastTheThresholdCancels() {
            watch(middle)
            mousePress(middle, 270, 50)
            mouseMove(middle, 270 + threshold / 2, 50)
            mouseMove(middle, 271 + threshold, 50)
            verify(middle.DragFilter.canceled)
            verify(!middle.down)
            mouseRelease(middle, 271 + threshold, 50)
            compare(clicks.count, 0)
            verify(!middle.DragFilter.canceled)
        }

        function test_orientationLimitsTheAxis() {
            middle.DragFilter.orientations = Qt.Vertical
            mousePress(middle, 200, 10)
            mouseMove(middle, 210, 10)
            mouseMove(middle, 220 + threshold, 10)
            verify(!middle.DragFilter.canceled)
            mouseMove(middle, 220 + threshold, 11 + threshold)
            verify(middle.DragFilter.canceled)
            mouseRelease(middle, 220 + threshold, 11 + threshold)
        }

        // Rotated by 90 degrees, a vertical-only filter tracks the screen's
        // vertical axis: the window's horizontal one.
        function test_singleOrientationSwapsWhenRotated() {
            mousePress(rotatedRow, 200, 10)
            mouseMove(rotatedRow, 200, 20)
            mouseMove(rotatedRow, 200, 11 + threshold)
            verify(!rotatedRow.DragFilter.canceled)
            mouseMove(rotatedRow, 201 + threshold, 11 + threshold)
            verify(rotatedRow.DragFilter.canceled)
            mouseRelease(rotatedRow, 201 + threshold, 11 + threshold)
        }

        // --- the same with a finger (touch delivered to the MouseArea) -----
        function test_touchAtTheEdgeDoesNotClick() {
            watch(top)
            var t = touchEvent(top)
            t.press(0, top, 270, 10).commit()
            verify(top.DragFilter.canceled)
            t.release(0, top, 270, 10).commit()
            compare(clicks.count, 0)
            verify(!top.DragFilter.canceled)
        }

        function test_touchMovePastTheThresholdDoesNotClick() {
            watch(middle)
            var t = touchEvent(middle)
            t.press(0, middle, 270, 50).commit()
            t.move(0, middle, 270 + threshold / 2, 50).commit()
            t.move(0, middle, 271 + threshold, 50).commit()
            // Qt Quick delivers a held-back (compressed) touch move with
            // the next frame.
            tryCompare(middle.DragFilter, "canceled", true)
            t.release(0, middle, 271 + threshold, 50).commit()
            compare(clicks.count, 0)
            verify(!middle.DragFilter.canceled)
        }

        function test_touchTapClicks() {
            watch(middle)
            var t = touchEvent(middle)
            t.press(0, middle, 270, 50).commit()
            t.release(0, middle, 270, 50).commit()
            compare(clicks.count, 1)
        }

        // --- cancelClick ---------------------------------------------------
        function test_cancelClick() {
            watch(middle)
            mousePress(middle, 270, 50)
            middle.DragFilter.cancelClick()
            verify(!middle.DragFilter.canceled)
            verify(!middle.pressed)
            mouseRelease(middle, 270, 50)
            compare(clicks.count, 0)
        }

        // --- a list row away from the screen edges ------------------------
        function holdAt(y) {
            mousePress(row, row.width / 2, y)
            tryCompare(row, "menuOpen", true, 2000)
            mouseRelease(row, row.width / 2, y)
            menu.close()
            tryCompare(row, "menuOpen", false)
            wait(400)
        }

        function test_longPressOnARowOpensItsMenu() {
            verify(row._screenMargin > 0)
            mousePress(row, row.width / 2, 4)
            tryCompare(row, "highlighted", true)
            mouseRelease(row, row.width / 2, 4)
            holdAt(4)
            holdAt(row.contentItem.height / 2)
            holdAt(row.contentItem.height - 4)
        }

        function test_tapOnARowNearItsOwnEdgeClicks() {
            watch(row)
            mouseClick(row, row.width / 2, 4)
            mouseClick(row, row.width / 2, row.contentItem.height - 4)
            compare(clicks.count, 2)
        }
    }
}
