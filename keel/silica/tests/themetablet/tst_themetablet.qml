// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme's cover sizes on a large screen: a 1536x2048 offscreen screen of
// 10.1", pixelRatio 2.0 (tests/CMakeLists.txt). Silica's rule
// (design/silica-spec/3-look.adoc, "Constants — cover sizes", B12 Theme Q3):
// limit = evenRound(trunc((W - trunc(5 pL) - trunc(3.3333 pL) - trunc(M)) / 2));
// a large cover whose base height (374) is under it gets that height at
// its own aspect; the small one is its base pair scaled, even.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica

TestCase {
    name: "ThemeGeometryTablet"

    function test_profile() {
        compare(KeelSilica.Screen.width, 1536)
        verify(KeelSilica.Screen.sizeCategory >= KeelSilica.Screen.Large)
        compare(Theme.pixelRatio, 2.0)
        compare(Theme.paddingLarge, 48)
        compare(Theme.horizontalPageMargin, 96)
    }

    // (1536 - 240 - 159 - 96) / 2 = 520 (truncated): 374 < 520, so the
    // large cover is 520 high and 520 x 234 / 374 = 325.3 -> 326 wide.
    function test_cover_sizes() {
        compare(Theme.coverSizeLarge.width, 326)
        compare(Theme.coverSizeLarge.height, 520)
        compare(Theme.coverSizeSmall.width, 296)
        compare(Theme.coverSizeSmall.height, 474)
    }
}
