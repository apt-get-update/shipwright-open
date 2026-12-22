// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A view that stops at its bounds fades its content as the finger keeps
// going past the bound, as in Silica: the first start drag distance past it
// is the threshold, BounceEffect.difference counts from there. Only an axis
// the view flicks along and whose content is larger than the view bounces
// (content that fits bounces only under a pulley menu).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: 3000
        boundsBehavior: Flickable.StopAtBounds
    }

    Private.BounceEffect {
        id: bounce
        flickable: flick
    }

    Component {
        id: viewComponent
        Item {
            property alias flick: f
            property alias bounce: b
            anchors.fill: parent
            Flickable {
                id: f
                anchors.fill: parent
                boundsBehavior: Flickable.StopAtBounds
            }
            Private.BounceEffect { id: b; flickable: f }
        }
    }

    TestCase {
        name: "BounceEffect"
        when: windowShown

        function test_difference_past_the_drag_distance() {
            var d = Qt.styleHints.startDragDistance
            verify(d > 2)
            compare(flick.contentY, 0)
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 301 + d - 2, 10)
            compare(bounce.difference, 0, "within the drag distance")
            verify(!bounce.active)
            mouseMove(root, 100, 301 + d + 20, 10)
            compare(flick.contentY, 0)
            fuzzyCompare(bounce.difference, 20, 0.5)
            verify(bounce.active)
            mouseRelease(root, 100, 301 + d + 20)
            compare(bounce.difference, 0)
        }

        function pullDown(view) {
            var d = Qt.styleHints.startDragDistance
            mousePress(root, 100, 300)
            mouseMove(root, 100, 301, 10)
            mouseMove(root, 100, 301 + d + 20, 10)
            mouseMove(root, 100, 301 + d + 40, 10)
            var difference = view.bounce.difference
            mouseRelease(root, 100, 301 + d + 40)
            return difference
        }

        function test_long_content_still_bounces() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 3000 })
            fuzzyCompare(pullDown(v), 40, 0.5)
        }

        function test_horizontal_view_does_not_bounce_vertically() {
            var v = createTemporaryObject(viewComponent, root,
                                          { "flick.contentHeight": 3000, "flick.contentWidth": 3000,
                                            "flick.flickableDirection": Flickable.HorizontalFlick })
            compare(pullDown(v), 0)
            verify(!v.bounce.active)
        }

        function test_content_that_fits_does_not_bounce() {
            var v = createTemporaryObject(viewComponent, root, { "flick.contentHeight": 500 })
            compare(pullDown(v), 0)
            v.flick.flickableDirection = Flickable.VerticalFlick
            compare(pullDown(v), 0)
        }
    }
}
