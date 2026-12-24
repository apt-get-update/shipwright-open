// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ApplicationWindow.defaultAllowedOrientations as Silica reads it
// (design/silica-spec/5-app-window-cover.adoc, DeclarativeWindow, CORRECTED
// 24/12, and its Differences row): the dconf key
// /desktop/sailfish/silica/default_allowed_orientations when it holds 1...15;
// unset or anything else: Portrait | Landscape | LandscapeInverted (11) when
// Screen.sizeCategory is below Large, else All (15). On the JP2601 (key
// unset, Medium screen): 11. _defaultPageOrientations stays Portrait.
// The window's value comes from the same rule with the process's key
// (tests/defaultorientations runs it with a key set).
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S // Silica's Screen, qualified (tst_screen.qml)
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 120
    height: 160

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    TestCase {
        name: "DefaultAllowedOrientations"
        when: windowShown

        function rule(value, category) {
            return Private.Config._keelDefaultAllowedOrientationsFor(value, category)
        }

        function test_unset_by_size_category() {
            var portraitLandscapes = Orientation.Portrait | Orientation.Landscape | Orientation.LandscapeInverted
            compare(portraitLandscapes, 11)
            compare(rule("", S.Screen.Small), portraitLandscapes)
            compare(rule("", S.Screen.Medium), portraitLandscapes)
            compare(rule("", S.Screen.Large), Orientation.All)
            compare(rule("", S.Screen.ExtraLarge), Orientation.All)
        }

        function test_key_values() {
            // 1...15 is taken as it is, whatever the screen.
            compare(rule("1", S.Screen.Medium), Orientation.Portrait)
            compare(rule("5", S.Screen.Large), Orientation.Portrait | Orientation.PortraitInverted)
            compare(rule("15", S.Screen.Medium), Orientation.All)
            compare(rule("3", S.Screen.ExtraLarge), 3)
            // As dconf prints other integer types and strings.
            compare(rule("uint32 7", S.Screen.Medium), 7)
            compare(rule("'2'", S.Screen.Medium), 2)
        }

        function test_invalid_values_fall_back() {
            compare(rule("0", S.Screen.Medium), 11)
            compare(rule("16", S.Screen.Medium), 11)
            compare(rule("-1", S.Screen.Medium), 11)
            compare(rule("abc", S.Screen.Medium), 11)
            compare(rule("0", S.Screen.Large), 15)
            compare(rule("99", S.Screen.ExtraLarge), 15)
        }

        function test_window_value() {
            var expected = Private.Config._keelDefaultAllowedOrientations(S.Screen.sizeCategory)
            verify(expected !== undefined)
            compare(app.defaultAllowedOrientations, expected)
            verify(app.defaultAllowedOrientations >= 1 && app.defaultAllowedOrientations <= 15)
            // Unchanged: the page default.
            compare(app._defaultPageOrientations, Orientation.Portrait)
        }
    }
}
