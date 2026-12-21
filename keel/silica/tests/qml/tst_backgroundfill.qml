// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Sailfish.Silica.Background's Fill namespace (background/Fill.qml) and
// Sailfish.Silica.private's BackgroundRectangle, against the background spec
// (design/silica-spec/6-background-gpu.adoc, sections 1 and 9): Fill.Mode
// Stretch 0, PreserveAspectFit 1, PreserveAspectByExpanding 2; a
// BackgroundRectangle with no colour set is transparent.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica.Background 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 200
    height: 100

    Rectangle {
        id: holder
        width: 40
        height: 40
        color: "red"
        Private.BackgroundRectangle {
            id: unset
            anchors.fill: parent
        }
    }

    Rectangle {
        id: colourHolder
        x: 50
        width: 10
        height: 10
        color: "red"
    }

    TestCase {
        name: "BackgroundFill"
        when: windowShown

        function test_fillModes() {
            compare(Fill.Stretch, 0)
            compare(Fill.PreserveAspectFit, 1)
            compare(Fill.PreserveAspectByExpanding, 2)
            compare(Fill.Mode.Stretch, 0)
            compare(Fill.Mode.PreserveAspectFit, 1)
            compare(Fill.Mode.PreserveAspectByExpanding, 2)
        }

        function test_backgroundRectangleDefaultTransparent() {
            compare(unset.color, Qt.rgba(0, 0, 0, 0))
            var image = grabImage(holder)
            var c = image.pixel(20, 20)
            compare(Math.round(c.r * 255), 255)
            compare(Math.round(c.g * 255), 0)
            compare(Math.round(c.b * 255), 0)
        }

        function test_backgroundRectangleColour() {
            var item = createTemporaryQmlObject("import Sailfish.Silica.private 1.0; BackgroundRectangle { width: 10; height: 10; color: \"blue\" }", colourHolder)
            var c = grabImage(colourHolder).pixel(5, 5)
            compare(Math.round(c.b * 255), 255)
            compare(Math.round(c.r * 255), 0)
        }
    }
}
