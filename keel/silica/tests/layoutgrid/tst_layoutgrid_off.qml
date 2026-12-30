// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// No guide lines over an app when the dconf key /sailfish/silica/layoutgrid
// is false or unset. Run alone, once for each (tests/CMakeLists.txt).
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    width: 540
    height: 960

    ApplicationWindow {
        id: app
        anchors.fill: parent
        initialPage: Component { Page { } }
    }

    TestCase {
        name: "LayoutGridOff"
        when: windowShown

        function test_no_grid() {
            compare(Private.Config.layoutGrid, false)
            for (var i = 0; i < app.children.length; ++i)
                verify(app.children[i].isLandscape === undefined, "child " + i)
        }
    }
}
