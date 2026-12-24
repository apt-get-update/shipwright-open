// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// defaultAllowedOrientations with the dconf key set (fake dconf: "5") on a
// Large screen (KEEL_SCREEN_DIAGONAL=10.1): the key wins over the screen
// size (design/silica-spec/5-app-window-cover.adoc, DeclarativeWindow,
// CORRECTED 24/12). Run alone (tests/CMakeLists.txt).
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S // Silica's Screen, qualified (tst_screen.qml)

Item {
    width: 120
    height: 160

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    TestCase {
        name: "DefaultAllowedOrientationsKey"

        function test_key_wins() {
            compare(S.Screen.sizeCategory, S.Screen.Large)
            compare(app.defaultAllowedOrientations, Orientation.Portrait | Orientation.PortraitInverted)
            compare(app._defaultPageOrientations, Orientation.Portrait)
        }
    }
}
