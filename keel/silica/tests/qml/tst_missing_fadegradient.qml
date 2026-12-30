// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// FadeGradient (Sailfish.Silica.private): its stops, which side is strong,
// and that they follow the properties.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 200
    height: 200

    Component {
        id: component
        FadeGradient { width: 20; height: 100 }
    }

    TestCase {
        name: "MissingFadeGradient"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function checkStops(item, positions, alphas) {
            var stops = item.gradient.stops
            compare(stops.length, 3)
            for (var i = 0; i < 3; ++i) {
                fuzzyCompare(stops[i].position, positions[i], 0.0001)
                fuzzyCompare(stops[i].color.a, alphas[i], 0.0001)
            }
        }

        function test_bottom_toolbar() {
            var item = createTemporaryObject(component, root)
            verify(item)
            compare(item.fadeOpacity, Theme.opacityHigh)
            compare(item.topDown, false)
            compare(item.color, "#000000")
            checkStops(item, [0, 0.8, 1], [0, 0.6, 0.6])
        }

        function test_top_toolbar() {
            var item = createTemporaryObject(component, root, { "topDown": true })
            verify(item)
            checkStops(item, [0, 0.2, 1], [0.6, 0.6, 0])
        }

        function test_live() {
            var item = createTemporaryObject(component, root)
            verify(item)
            item.fadeOpacity = 0.2
            // The colour's own alpha does not count.
            item.color = "#80ff0000"
            checkStops(item, [0, 0.8, 1], [0, 0.2, 0.2])
            compare(item.gradient.stops[2].color.r, 1)
            compare(item.gradient.stops[2].color.g, 0)
            item.topDown = true
            checkStops(item, [0, 0.2, 1], [0.2, 0.2, 0])
        }

        function test_drawn() {
            var item = createTemporaryObject(component, root, { "fadeOpacity": 1.0, "color": "#0000ff" })
            verify(item)
            var back = createTemporaryQmlObject("import QtQuick; Rectangle { width: 20; height: 100; color: 'white'; z: -1 }", root)
            verify(back)
            var image = grabImage(root)
            verify(image.red(10, 1) > 240)
            fuzzyCompare(image.red(10, 40), 255 * (1 - 0.40 / 0.8), 6)
            compare(image.red(10, 90), 0)
        }
    }
}
