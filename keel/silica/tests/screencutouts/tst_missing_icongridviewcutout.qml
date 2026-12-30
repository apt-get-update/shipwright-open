// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// IconGridViewBase (Sailfish.Silica.private) on the Jolla Phone's screen: in
// landscape the margin is clear of the camera cutout (66 px here). The
// screen, its cutout and the Theme sizes are those of tst_screencutouts.qml.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 1032
    height: 2272

    Component {
        id: component
        IconGridViewBase {}
    }

    TestCase {
        name: "MissingIconGridViewCutout"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function test_margin() {
            compare(S.Screen.topCutout.height, 66)
            var view = createTemporaryObject(component, root, { "height": 2272 })
            verify(view)
            // Without the settings of the machine that runs the test.
            view._launcherConfig = null
            compare(view.isPortrait, true)
            compare(view.horizontalMargin, 50)
            compare(view.columns, 5)
            compare(view.cellWidth, 200)

            view.orientation = Orientation.Landscape
            compare(view.horizontalMargin, 76)
            view.orientation = Orientation.LandscapeInverted
            compare(view.horizontalMargin, 76)
            view.orientation = Orientation.PortraitInverted
            compare(view.horizontalMargin, 50)
        }
    }
}
