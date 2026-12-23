// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme's paddings and cover sizes on a Jolla Phone (JP2601) profile: a
// 1032x2272 offscreen screen of 6.36", pixelRatio 1.5 (tests/CMakeLists.txt).
// Silica's rules: design/silica-spec/3-look.adoc, "Constants — cover sizes"
// and "padding" (B12 Theme Q3, Q5).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica

TestCase {
    name: "ThemeGeometryPhone"

    function test_profile() {
        compare(KeelSilica.Screen.width, 1032)
        compare(KeelSilica.Screen.sizeCategory, KeelSilica.Screen.Medium)
        compare(Theme.pixelRatio, 1.5)
    }

    function test_padding() {
        compare(Theme.paddingSmall, 10)
        compare(Theme.paddingMedium, 20)
        compare(Theme.paddingLarge, 40)
    }

    // Phones: side room 2 x trunc(10 + 40) = 100; Large (1032 - 100 - 40) / 2
    // = 446, Small (1032 - 100 - 80) / 3 = 284; heights at 237/148, even.
    function test_cover_sizes() {
        compare(Theme.coverSizeLarge.width, 446)
        compare(Theme.coverSizeLarge.height, 714)
        compare(Theme.coverSizeSmall.width, 284)
        compare(Theme.coverSizeSmall.height, 454)
    }
}
