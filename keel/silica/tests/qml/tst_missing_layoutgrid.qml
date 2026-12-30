// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// LayoutGrid (Sailfish.Silica.private): the guide lines over an app, in
// portrait and landscape.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 960
    property alias __silica_applicationwindow_instance: win

    Component {
        id: component
        LayoutGrid {}
    }
    Component {
        id: landscapePage
        Page { allowedOrientations: Orientation.Landscape }
    }

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { allowedOrientations: Orientation.Portrait } }
    }

    TestCase {
        name: "MissingLayoutGrid"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            tryVerify(function() { return win.pageStack.currentPage })
        }

        function line(grid, name) {
            for (var i = 0; i < grid.children.length; ++i) {
                if (grid.children[i].objectName === name)
                    return grid.children[i]
            }
            fail("no line " + name)
        }

        function checkLines(grid, width, height, headerHeight) {
            var thick = Math.round(Theme.paddingSmall / 3)
            verify(thick > 0)
            compare(grid.width, width)
            compare(grid.height, height)
            // name, x, y, width, height, opacity
            var lines = [
                ["header", 0, headerHeight, width, thick, Theme.opacityLow],
                ["verticalMiddle", 0, (height - thick) / 2, width, thick, Theme.opacityLow],
                ["horizontalMiddle", (width - thick) / 2, 0, thick, height, Theme.opacityLow],
                ["leftMargin", Theme.horizontalPageMargin, 0, thick, height, Theme.opacityHigh],
                ["rightMargin", width - Theme.horizontalPageMargin - thick, 0, thick, height, Theme.opacityHigh]]
            for (var i = 0; i < lines.length; ++i) {
                var item = line(grid, lines[i][0])
                fuzzyCompare(item.x, lines[i][1], 0.6, lines[i][0] + " x")
                fuzzyCompare(item.y, lines[i][2], 0.6, lines[i][0] + " y")
                compare(item.width, lines[i][3], lines[i][0] + " width")
                compare(item.height, lines[i][4], lines[i][0] + " height")
                fuzzyCompare(item.opacity, lines[i][5], 0.001, lines[i][0] + " opacity")
                compare(item.color, grid.color)
            }
        }

        function test_portrait_then_landscape() {
            var grid = createTemporaryObject(component, win)
            verify(grid)
            compare(grid.z, 1000)
            compare(grid.color, grid.palette.highlightColor)
            compare(grid.orientation, Orientation.Portrait)
            compare(grid.isLandscape, false)
            compare(grid.rotation, 0)
            checkLines(grid, 540, 960, Theme.itemSizeLarge)

            win.pageStack.push(landscapePage, {}, PageStackAction.Immediate)
            tryCompare(grid, "orientation", Orientation.Landscape)
            compare(grid.isLandscape, true)
            tryCompare(grid, "rotation", 90)
            tryCompare(grid, "width", 960)
            checkLines(grid, 960, 540, Theme.itemSizeSmall)
            // Centred, so that it covers the window when turned.
            var corner = grid.mapToItem(win, 0, 0)
            fuzzyCompare(corner.x, 540, 0.6)
            fuzzyCompare(corner.y, 0, 0.6)

            grid.color = "red"
            compare(line(grid, "header").color, "#ff0000")
        }
    }
}
