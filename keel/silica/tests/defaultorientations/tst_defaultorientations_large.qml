// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// defaultAllowedOrientations with the dconf key unset (fake dconf) on a
// Large screen (KEEL_SCREEN_DIAGONAL=10.1): All (design/silica-spec/
// 5-app-window-cover.adoc, DeclarativeWindow, CORRECTED 24/12). Run alone
// (tests/CMakeLists.txt).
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
        name: "DefaultAllowedOrientationsLarge"

        function test_large_unset() {
            compare(S.Screen.sizeCategory, S.Screen.Large)
            compare(app.defaultAllowedOrientations, Orientation.All)
            compare(app._defaultPageOrientations, Orientation.Portrait)
        }
    }
}
