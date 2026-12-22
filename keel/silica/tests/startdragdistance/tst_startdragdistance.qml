// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Qt's start drag distance is Theme's from the start: importing
// Sailfish.Silica sets it, before any item (or Theme) is made, as the
// phone's platform does. Nothing here touches Theme before the test. In a
// directory of its own: the hint is application-wide, so an earlier test
// file in the same process would have set it already. Run with
// KEEL_THEME_PIXEL_RATIO=1.5 (tests/CMakeLists.txt): 20 x 1.5 = 30, the
// phone's value (design/silica-spec/phone-values.adoc).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
// For Theme's ambience (its pixel ratio): Theme made before any document
// imports Keel finds no Keel.Ambience (theme.cpp attach(); open).
import Keel 1.0

Item {
    id: root
    width: 100
    height: 100

    property int early: -1
    Component.onCompleted: early = Qt.styleHints.startDragDistance

    TestCase {
        name: "StartDragDistance"
        when: windowShown

        function test_set_before_any_item() {
            compare(root.early, 30, "Qt's distance before Theme was used")
            compare(Theme.startDragDistance, 30)
            compare(Qt.styleHints.startDragDistance, Theme.startDragDistance)
        }
    }
}
