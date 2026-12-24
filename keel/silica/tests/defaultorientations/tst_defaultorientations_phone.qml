// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// defaultAllowedOrientations as on the JP2601: dconf key unset (fake
// dconf), Medium screen (KEEL_SCREEN_DIAGONAL=6.3): Portrait | Landscape |
// LandscapeInverted = 11 (design/silica-spec/5-app-window-cover.adoc,
// DeclarativeWindow, CORRECTED 24/12). Run alone (tests/CMakeLists.txt).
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
        name: "DefaultAllowedOrientationsPhone"

        function test_phone_unset() {
            compare(S.Screen.sizeCategory, S.Screen.Medium)
            compare(app.defaultAllowedOrientations,
                    Orientation.Portrait | Orientation.Landscape | Orientation.LandscapeInverted)
            compare(app.defaultAllowedOrientations, 11)
            compare(app._defaultPageOrientations, Orientation.Portrait)
        }
    }
}
