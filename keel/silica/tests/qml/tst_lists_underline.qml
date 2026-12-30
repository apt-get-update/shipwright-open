// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Underline (Sailfish.Silica.private) takes no width by itself, as in
// Silica; a Separator given a width draws its line over all of it.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 100

    Rectangle { anchors.fill: parent; color: "black" }

    Private.Underline {
        id: bare
        implicitHeight: 2
        primaryColor: "white"
        secondaryColor: "transparent"
    }
    Private.Underline {
        id: wide
        y: 20
        width: parent.width
        implicitHeight: 10
        primaryColor: "white"
        secondaryColor: "white"
    }
    Separator {
        id: separator
        y: 40
        width: parent.width
        implicitHeight: 10
        color: "white"
    }

    TestCase {
        name: "ListsUnderline"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function test_width() {
            compare(bare.width, 0)
            compare(bare.implicitWidth, 0)
            compare(bare.height, 2)
        }

        function test_given_width() {
            compare(wide.width, 540)
            var img = grabImage(root)
            compare(img.red(5, 25), 255)
            compare(img.red(535, 25), 255)
            verify(img.red(5, 45) > 100)
        }
    }
}
