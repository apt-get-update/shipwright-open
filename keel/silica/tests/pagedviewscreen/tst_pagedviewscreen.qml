// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PagedView's moveDragThreshold without a usable primary screen: Silica's
// Screen.width is 540 when there is no primary screen or its size is
// invalid, so the threshold is 540 / 6 = 90 (1-page-stack.adoc, PagedView
// "Defaults"). Run on an offscreen platform with no screen and with a
// -1 x -1 one (tests/CMakeLists.txt).
import QtQuick
import QtTest
import Sailfish.Silica

Item {
    id: root
    width: 400
    height: 600

    Component {
        id: pagedView
        PagedView {
            width: 400
            height: 600
            model: 2
            delegate: Item {}
        }
    }

    TestCase {
        name: "PagedViewScreen"

        function test_threshold_falls_back_to_540() {
            var v = createTemporaryObject(pagedView, root)
            verify(v)
            compare(v.moveDragThreshold, 90)
        }
    }
}
