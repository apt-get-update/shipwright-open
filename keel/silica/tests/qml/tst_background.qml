// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Sailfish.Silica.Background's Corners and ColorBackground
// (background/Corners.qml, background/ColorBackground.qml), against the
// background spec (design/silica-spec/6-background-gpu.adoc): the Corners
// flag values, and a ColorBackground covers each pixel once, so a
// translucent colour (or a translucent item, as the remorse band is) shows
// the same alpha in its square corners as in its middle, and nothing outside
// a rounded corner's arc.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 400
    height: 300

    Rectangle {
        id: translucentHolder
        width: 100
        height: 60
        color: "black"
        ColorBackground {
            id: translucent
            anchors.fill: parent
            color: Qt.rgba(1, 1, 1, 0.5)
            radius: 20
            roundedCorners: Corners.TopRight | Corners.BottomLeft
        }
    }

    Rectangle {
        id: fadedHolder
        y: 100
        width: 100
        height: 60
        color: "black"
        ColorBackground {
            id: faded
            anchors.fill: parent
            color: "white"
            opacity: 0.5
            radius: 20
            roundedCorners: Corners.None
        }
    }

    Rectangle {
        id: allHolder
        y: 200
        width: 100
        height: 60
        color: "black"
        ColorBackground {
            id: all
            anchors.fill: parent
            color: Qt.rgba(1, 1, 1, 0.5)
            radius: 20
        }
    }

    TestCase {
        name: "Background"
        when: windowShown

        // Red channel 0..255 at (x, y), from a grab over black.
        function level(image, x, y) {
            return Math.round(image.pixel(x, y).r * 255)
        }

        function near(actual, expected, what) {
            verify(Math.abs(actual - expected) <= 3, what + ": " + actual + ", expected " + expected)
        }

        function test_cornerValues() {
            // Spec section 1, Corners: clockwise from the top left.
            compare(Corners.None, 0)
            compare(Corners.TopLeft, 1)
            compare(Corners.TopRight, 2)
            compare(Corners.BottomRight, 4)
            compare(Corners.BottomLeft, 8)
            compare(Corners.All, 15)
            compare(Corners.TopRight | Corners.BottomRight, 6)  // RemorseBase's band
        }

        function test_defaults() {
            var item = createTemporaryQmlObject("import Sailfish.Silica.Background 1.0; ColorBackground {}", root)
            compare(item.roundedCorners, Corners.All)
            compare(item.radius, 0)
        }

        function test_translucentColourCoveredOnce() {
            var image = grabImage(translucentHolder)
            var half = level(image, 50, 30)
            near(half, 128, "middle")
            // Square corners (TopLeft, BottomRight): the colour's own alpha,
            // at the very corner and inside where an arc would be.
            near(level(image, 1, 1), half, "top-left corner")
            near(level(image, 14, 14), half, "top-left, inside the arc")
            near(level(image, 6, 10), half, "top-left, near the edge")
            near(level(image, 98, 58), half, "bottom-right corner")
            near(level(image, 85, 45), half, "bottom-right, inside the arc")
            // Rounded corners (TopRight, BottomLeft): clear outside the arc,
            // the colour inside it.
            near(level(image, 98, 1), 0, "top-right, outside the arc")
            near(level(image, 1, 58), 0, "bottom-left, outside the arc")
            near(level(image, 86, 14), half, "top-right, inside the arc")
            near(level(image, 14, 46), half, "bottom-left, inside the arc")
        }

        function test_translucentItemCoveredOnce() {
            // RemorseBase fades its ColorBackground with the item's opacity.
            var image = grabImage(fadedHolder)
            var half = level(image, 50, 30)
            near(half, 128, "middle")
            near(level(image, 14, 14), half, "top-left")
            near(level(image, 86, 14), half, "top-right")
            near(level(image, 14, 46), half, "bottom-left")
            near(level(image, 86, 46), half, "bottom-right")
        }

        function test_allRounded() {
            var image = grabImage(allHolder)
            near(level(image, 50, 30), 128, "middle")
            near(level(image, 1, 1), 0, "top-left")
            near(level(image, 98, 1), 0, "top-right")
            near(level(image, 1, 58), 0, "bottom-left")
            near(level(image, 98, 58), 0, "bottom-right")
            near(level(image, 14, 14), 128, "top-left, inside the arc")
        }

        function test_flagsFollowChanges() {
            translucent.roundedCorners = Corners.TopLeft
            var image = grabImage(translucentHolder)
            near(level(image, 1, 1), 0, "top-left now rounded")
            near(level(image, 98, 1), 128, "top-right now square")
            near(level(image, 86, 14), 128, "top-right inside")
            translucent.roundedCorners = Corners.TopRight | Corners.BottomLeft
        }
    }
}
