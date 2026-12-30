// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The designers' guide lines over an app: ApplicationWindow makes them when
// the dconf key /sailfish/silica/layoutgrid is true, or KEEL_LAYOUT_GRID is
// set. Run alone, once for each (tests/CMakeLists.txt).
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    ApplicationWindow {
        id: app
        anchors.fill: parent
        initialPage: Component { Page { allowedOrientations: Orientation.Portrait } }
    }
    Component { id: landscapePage; Page { allowedOrientations: Orientation.Landscape } }
    // An app that pushes its first page itself.
    ApplicationWindow {
        id: bare
        anchors.fill: parent
        visible: false
    }

    TestCase {
        name: "LayoutGridOn"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function grids(window) {
            var found = []
            for (var i = 0; i < window.children.length; ++i) {
                if (window.children[i].isLandscape !== undefined)
                    found.push(window.children[i])
            }
            return found
        }

        function test_grid() {
            compare(Private.Config.layoutGrid, true)
            compare(grids(app).length, 1)
            var grid = grids(app)[0]
            compare(grid.z, 1000)
            compare(grid.width, 540)
            compare(grid.height, 960)
            compare(grid.orientation, app.pageStack.currentOrientation)
            compare(grid.color, app.palette.highlightColor)
            compare(grids(bare).length, 1)
        }

        // It turns with the page.
        function test_turns() {
            var grid = grids(app)[0]
            verify(grid)
            app.pageStack.push(landscapePage, {}, PageStackAction.Immediate)
            tryCompare(grid, "isLandscape", true)
            tryCompare(grid, "rotation", 90)
            compare(grid.width, 960)
            app.pageStack.pop(undefined, PageStackAction.Immediate)
            tryCompare(grid, "isLandscape", false)
        }
    }
}
