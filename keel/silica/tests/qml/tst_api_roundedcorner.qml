// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Screen's corners are RoundedCorner objects, as in Silica, each the same
// object on every read (tests/screencutouts reads their values).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S

Item {
    TestCase {
        name: "ApiRoundedCorner"

        function init() { failOnWarning(/.?/) }

        function test_roundedCorner() {
            var names = ["topLeftCorner", "topRightCorner", "bottomLeftCorner", "bottomRightCorner"]
            for (var i = 0; i < names.length; ++i) {
                var corner = S.Screen[names[i]]
                verify(corner)
                verify(corner instanceof RoundedCorner, names[i])
                compare(corner.radius, 0)
                compare(corner.x, 0)
                compare(corner.y, 0)
                verify(corner === S.Screen[names[i]])
            }
        }
    }
}
