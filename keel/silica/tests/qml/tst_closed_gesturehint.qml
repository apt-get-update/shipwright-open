// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GestureHintAnimation (private): the wiggle of a held remorse banner. To the
// left first, as far to both sides, 600 ms a cycle, and back at 0 after the
// release: the banner does not stay out of place.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 960

    Item {
        id: onProperty
        property real offset
        GestureHintAnimation on offset {
            id: valueSource
            running: false
        }
    }

    Item { id: moved }
    Loader { id: targeted }

    // As the remorse banners are.
    SwipeItem {
        id: banner
        y: 400
        height: 100
    }

    TestCase {
        name: "ClosedGestureHint"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
        }

        function test_both_sides_and_back_to_zero() {
            var values = []
            var record = function() { values.push(onProperty.offset) }
            onProperty.offsetChanged.connect(record)
            valueSource.running = true
            tryVerify(function() { return onProperty.offset < 0 }, 140, "left first")
            verify(Math.max.apply(null, values) <= 0, "left first: " + values)
            wait(500)
            valueSource.running = false
            wait(700)
            onProperty.offsetChanged.disconnect(record)
            compare(onProperty.offset, 0)
            fuzzyCompare(Math.min.apply(null, values), -Theme.paddingSmall, 0.5)
            fuzzyCompare(Math.max.apply(null, values), Theme.paddingSmall, 0.5)
        }

        // Released in the middle of the wiggle.
        function test_released_banner_settles() {
            mousePress(banner, 100, 50)
            tryCompare(banner, "_longPress", true, 2000)
            var hint = banner.contentItem.transform[0]
            verify(hint !== undefined)
            tryVerify(function() { return Math.abs(hint.x) > Theme.paddingSmall / 2 })
            mouseRelease(banner, 100, 50)
            wait(700)
            compare(hint.x, 0)
            wait(200)
            compare(hint.x, 0)
        }

        function test_target_property_amplitude() {
            targeted.setSource("data/ClosedGestureHint.qml", { "moved": moved })
            compare(targeted.status, Loader.Ready)
            tryVerify(function() { return moved.y < -20 }, 1000)
            tryVerify(function() { return moved.y > 20 }, 1000)
            targeted.item.running = false
            tryCompare(moved, "y", 0, 1000)
            targeted.source = ""
        }
    }
}
