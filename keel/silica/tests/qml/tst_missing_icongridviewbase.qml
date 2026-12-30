// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// IconGridViewBase (Sailfish.Silica.private): the launcher's cells, from the
// room there is, the orientation and the launcher_* settings.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 1032
    height: 2000

    Component {
        id: component
        IconGridViewBase {
            height: 1500
            model: 30
            delegate: Item {
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
            }
        }
    }
    // Fixed sizes, whatever the host's Theme.
    readonly property var phone: ({ "horizontalMargin": 50, "minimumDelegateSize": 128,
                                    "minimumCellWidth": 188, "minimumCellHeight": 240 })
    // What Nemo.Configuration's group holds.
    Component {
        id: settings
        QtObject {
            property int launcher_horizontal_margin
            property int launcher_rows_portrait
            property int launcher_rows_landscape
            property int launcher_columns_portrait
            property int launcher_columns_landscape
        }
    }
    Component {
        id: page
        Page {
            property alias grid: grid
            IconGridViewBase { id: grid; height: 400 }
        }
    }

    TestCase {
        name: "MissingIconGridViewBase"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function create(properties) {
            var view = createTemporaryObject(component, root, properties)
            verify(view)
            verify(view.columns > 0)
            verify(view.rows > 0)
            return view
        }
        // Without the settings of the machine that runs the test.
        function createUnset(properties) {
            var view = create(properties)
            view._launcherConfig = createTemporaryObject(settings, root)
            return view
        }

        function test_defaults() {
            var view = createUnset({})
            var large = KeelSilica.Screen.sizeCategory >= KeelSilica.Screen.Large
            compare(view.largeScreen, large)
            compare(view.pageHeight, 1500)
            compare(view.launcherItemSpacing, Theme.paddingSmall)
            compare(view.minimumDelegateSize, Theme.iconSizeLauncher)
            compare(view.launcherLabelFontSize, Theme.fontSizeTiny)
            compare(view.orientation, Orientation.Portrait)
            compare(view.isPortrait, true)
            compare(view.horizontalMargin, large ? 6 * Theme.paddingLarge : Theme.paddingLarge + Theme.paddingSmall)
            if (large) {
                fuzzyCompare(view.minimumCellWidth, 1.6 * Theme.itemSizeExtraLarge, 0.01)
                fuzzyCompare(view.minimumCellHeight, 1.6 * Theme.itemSizeExtraLarge, 0.01)
            } else {
                var sum = Theme.iconSizeLauncher + Theme.paddingLarge + Theme.paddingMedium
                compare(view.minimumCellWidth, sum)
                var line = view.minimumCellHeight - sum - Theme.paddingSmall
                verify(line >= Theme.fontSizeTiny && line < 2 * Theme.fontSizeTiny, "label line " + line)
                view.launcherLabelFontSize = 2 * Theme.fontSizeTiny
                verify(view.minimumCellHeight > sum + Theme.paddingSmall + 1.5 * line, "follows the font size")
            }
        }

        function test_cells() {
            var view = createUnset(root.phone)
            // floor(1032 / 188) = 5 columns, floor(1500 / 240) = 6 rows
            compare(view.columns, 5)
            compare(view.rows, 6)
            compare(view.initialCellWidth, 186)       // (1032 - 2 x 50) / 5 = 186.4
            compare(view.cellWidth, 200)              // 186 + 58 / 4 = 200.5
            compare(view.cellHeight, 250)
            compare(view.width, 1000)
            compare(view.x, 16)
            // The outer icons end at the margin.
            fuzzyCompare(view.x + (view.cellWidth - 128) / 2, 50, 3)
        }

        function test_minimum_columns_and_rows() {
            var view = createUnset(root.phone)
            view.minimumCellWidth = 1000
            view.minimumCellHeight = 1400
            compare(view.columns, 4)
            compare(view.rows, 6)
            view.orientation = Orientation.LandscapeInverted
            compare(view.isPortrait, false)
            compare(view.columns, 6)
            compare(view.rows, 3)
            compare(view.cellHeight, 500)
            view.orientation = Orientation.PortraitInverted
            compare(view.isPortrait, true)
        }

        // The cells may be wider than the parent has room for.
        function test_wider_than_parent() {
            var view = createUnset(root.phone)
            view.horizontalMargin = 0
            view.columns = 4
            compare(view.cellWidth, 301)              // 258 + 130 / 3 = 301.3
            compare(view.width, 1204)
            compare(view.x, -86)
        }

        function test_page_height_and_one_column() {
            var view = createUnset(root.phone)
            view.pageHeight = 1000
            view.rows = 3
            compare(view.cellHeight, 333)
            view.columns = 1
            compare(view.cellWidth, 932)
        }

        function test_settings() {
            var view = createUnset({ "minimumDelegateSize": 128, "minimumCellWidth": 188, "minimumCellHeight": 240 })
            var margin = view.horizontalMargin
            var config = view._launcherConfig
            config.launcher_columns_portrait = 3
            config.launcher_rows_portrait = 4
            config.launcher_horizontal_margin = 7
            compare(view.columns, 3)
            compare(view.rows, 4)
            compare(view.horizontalMargin, 7)
            config.launcher_columns_landscape = 9
            config.launcher_rows_landscape = 2
            compare(view.columns, 3)
            compare(view.rows, 4)
            view.orientation = Orientation.Landscape
            compare(view.columns, 9)
            compare(view.rows, 2)
            config.launcher_columns_landscape = 0
            config.launcher_rows_landscape = 0
            config.launcher_horizontal_margin = 0
            compare(view.columns, 6)
            compare(view.rows, 6)
            verify(view.horizontalMargin >= margin)
        }

        // Read from Nemo.Configuration, where there is one.
        function test_settings_object() {
            var available = true
            try {
                createTemporaryQmlObject("import Nemo.Configuration 1.0; ConfigurationValue {}", root)
            } catch (e) {
                available = false
            }
            if (!available)
                skip("no Nemo.Configuration")
            var view = create({})
            verify(view._launcherConfig)
            compare(view._launcherConfig.path, "/desktop/sailfish/experimental")
            var names = ["launcher_horizontal_margin", "launcher_rows_portrait", "launcher_rows_landscape",
                         "launcher_columns_portrait", "launcher_columns_landscape"]
            for (var i = 0; i < names.length; ++i)
                compare(typeof view._launcherConfig[names[i]], "number", names[i])
        }

        function test_orientation_of_page() {
            var p = createTemporaryObject(page, root)
            verify(p)
            compare(p.grid._page, p)
            compare(p.grid.orientation, p.orientation)
            p.orientation = Orientation.Landscape
            compare(p.grid.orientation, Orientation.Landscape)
            compare(p.grid.isPortrait, false)
        }
    }
}
