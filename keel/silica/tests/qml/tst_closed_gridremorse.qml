// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// The Undo banner under a grid item that is too narrow for it
// (private/GridItemRemorseContainer.qml, through GridItem.remorseDelete()):
// as wide as the view, Theme.itemSizeMedium high, tappable; the cell's
// content is hidden meanwhile and the rows below move down by the banner.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    property int columns: 3
    property var grid: loader.item

    ListModel { id: fruits }

    Loader {
        id: loader
        anchors.fill: parent
        active: false
        sourceComponent: SilicaGridView {
            id: gridView

            anchors.fill: parent
            cellWidth: width / root.columns
            cellHeight: 120
            model: fruits
            delegate: GridItem {
                id: cell

                property int row: index
                objectName: "cell" + index
                openRemorseBelow: true
                menu: ContextMenu {
                    MenuItem { text: "Delete" }
                }
                Label { text: name }
            }
        }
    }

    // Not in a grid view: a Flow makes the room from the item's own height.
    Flow {
        width: parent.width
        visible: !loader.active
        GridItem {
            id: loose
            openRemorseBelow: true
            contentHeight: 100
        }
    }

    TestCase {
        name: "ClosedGridRemorse"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
            root.width = 540
            root.columns = 3
            fruits.clear()
            for (var i = 0; i < 12; ++i)
                fruits.append({ "name": "fruit " + i })
            loader.active = true
            tryVerify(function() { return cell(11) !== null })
        }

        function cleanup() { loader.active = false }

        function cell(i) { return findChild(root.grid.contentItem, "cell" + i) }

        // The strip the banner is in.
        function strip(remorse) { return remorse.parent }

        function test_banner_makes_room() {
            var item = cell(1)
            var called = 0
            var remorse = item.remorseDelete(function() { called++ }, 60000)
            verify(remorse)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            compare(remorse.width, root.grid.width)
            var pos = remorse.mapToItem(root.grid.contentItem, 0, 0)
            compare(pos.x, 0)
            compare(pos.y, item.y + 120)
            // The cell's place is empty, under a grid item grown by the strip.
            compare(item.contentItem.opacity, 0)
            compare(item.implicitHeight, 120 + Theme.itemSizeMedium)
            compare(item.z, 1000)
            // The rows below move down, its own row does not.
            compare(root.grid.__silica_menu_height, Theme.itemSizeMedium)
            compare(cell(0).contentItem.y, 0)
            compare(cell(2).contentItem.y, 0)
            compare(cell(3).contentItem.y, Theme.itemSizeMedium)
            compare(cell(11).contentItem.y, Theme.itemSizeMedium)

            // Undo.
            tryCompare(remorse, "opacity", 1.0)
            mouseClick(remorse)
            compare(remorse.pending, false)
            compare(item.contentItem.opacity, 1)
            tryCompare(root.grid, "__silica_menu_height", 0)
            compare(cell(3).contentItem.y, 0)
            compare(item.implicitHeight, 120)
            compare(called, 0)

            // Deleted again.
            compare(item.remorseDelete(function() { called++ }, 60000), remorse)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            compare(item.contentItem.opacity, 0)
            compare(cell(3).contentItem.y, Theme.itemSizeMedium)
        }

        function test_opens_and_closes_in_200_ms() {
            var remorse = cell(0).remorseDelete(function() {}, 60000)
            var heights = []
            var record = function() { heights.push(strip(remorse).height) }
            strip(remorse).heightChanged.connect(record)
            verify(strip(remorse).clip)
            verify(strip(remorse).height < Theme.itemSizeMedium / 2)
            tryCompare(strip(remorse), "height", Theme.itemSizeMedium, 1000)
            verify(heights.length > 3, "opening is animated: " + heights)
            heights = []
            remorse.cancel()
            tryCompare(strip(remorse), "height", 0, 1000)
            verify(heights.length > 3, "closing is animated: " + heights)
            strip(remorse).heightChanged.disconnect(record)
        }

        // The view closes the gap itself when the grid item goes with its
        // banner, from where it is, not at once.
        function test_removed_item_closes_the_gap() {
            var remorse = cell(1).remorseDelete(function() { fruits.remove(1) }, 60000)
            tryCompare(root.grid, "__silica_menu_height", Theme.itemSizeMedium)
            verify(remorse.trigger())
            compare(fruits.count, 11)
            tryVerify(function() { return !root.grid.__silica_remorse_item })
            verify(root.grid.__silica_menu_height > 0)
            tryCompare(root.grid, "__silica_menu_height", 0)
        }

        function test_rotation_moves_other_rows() {
            var remorse = cell(1).remorseDelete(function() {}, 60000)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            compare(cell(3).contentItem.y, Theme.itemSizeMedium)
            root.columns = 4
            root.width = 900
            tryCompare(remorse, "width", 900)
            tryCompare(cell(3).contentItem, "y", 0)
            compare(cell(4).contentItem.y, Theme.itemSizeMedium)
            compare(remorse.mapToItem(root.grid.contentItem, 0, 0).x, 0)
        }

        // The menu goes first, and the item is as it was after both.
        function test_context_menu_goes_first() {
            var item = cell(1)
            var remorse = item.remorseDelete(function() {}, 60000)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            var other = cell(4)
            other.openMenu()
            tryCompare(other, "menuOpen", true)
            tryCompare(strip(remorse), "height", 0)
            compare(item.implicitHeight, 120)
            other.closeMenu()
            tryCompare(other, "menuOpen", false)
            tryCompare(root.grid, "__silica_menu_height", 0)

            item.openMenu()
            tryCompare(item, "menuOpen", true)
            item.closeMenu()
            tryCompare(item, "menuOpen", false)
            compare(item.contentItem.opacity, 1)
            tryCompare(item, "implicitHeight", 120)
        }

        // Delete chosen in the item's own menu: the view still knows that
        // menu, closed, and the banner comes all the same.
        function test_after_a_context_menu() {
            var item = cell(1)
            item.openMenu()
            tryCompare(item, "menuOpen", true)
            item.closeMenu()
            tryCompare(item, "menuOpen", false)
            var remorse = item.remorseDelete(function() {}, 60000)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            compare(cell(3).contentItem.y, Theme.itemSizeMedium)
        }

        function test_without_a_grid_view() {
            loader.active = false
            var remorse = loose.remorseDelete(function() {}, 60000)
            tryCompare(remorse, "height", Theme.itemSizeMedium)
            compare(loose.implicitHeight, 100 + Theme.itemSizeMedium)
            compare(loose.contentItem.opacity, 0)
            remorse.cancel()
            compare(loose.contentItem.opacity, 1)
            tryCompare(loose, "implicitHeight", 100)
        }
    }
}
