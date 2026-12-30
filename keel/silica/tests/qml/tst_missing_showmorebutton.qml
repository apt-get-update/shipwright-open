// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ShowMoreButton (Sailfish.Silica.private): its text, size and layout, and
// how it lights up while pressed.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 400

    Component {
        id: component
        ShowMoreButton {}
    }
    SignalSpy { id: spy; signalName: "clicked" }

    TestCase {
        name: "MissingShowMoreButton"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function create(properties) {
            var button = createTemporaryObject(component, root, properties)
            verify(button)
            var parts = { "button": button }
            for (var i = 0; i < button.children.length; ++i) {
                var child = button.children[i]
                if (child.truncationMode !== undefined)
                    parts.label = child
                else if (child.source !== undefined)
                    parts.dots = child
            }
            verify(parts.label)
            verify(parts.dots)
            return parts
        }

        function test_defaults() {
            var p = create({})
            compare(p.button.defaultText, "Show more")
            compare(p.button.text, "Show more")
            compare(p.label.text, "Show more")
            compare(p.label.font.pixelSize, Theme.fontSizeExtraSmall)
            compare(p.label.truncationMode, TruncationMode.Fade)
            compare(p.button.horizontalAlignment, Text.AlignLeft)
            compare(p.dots.source.toString(), "image://theme/icon-lock-more")
            compare(p.dots.width, Theme.iconSizeSmallPlus)
            compare(p.dots.height, Theme.iconSizeSmallPlus)
            compare(p.button.implicitWidth, p.label.implicitWidth + Theme.paddingSmall + Theme.iconSizeSmallPlus)
            compare(p.button.implicitHeight, p.label.height)
            compare(p.button.width, p.button.implicitWidth)

            p.button.text = "More of it"
            compare(p.label.text, "More of it")
        }

        function test_left() {
            var p = create({ "width": 500 })
            compare(p.label.x, 0)
            compare(p.label.width, p.label.implicitWidth)
            compare(p.dots.x, p.label.width + Theme.paddingSmall)
            fuzzyCompare(p.dots.y + p.dots.height / 2, p.label.y + p.label.height / 2, 1)
        }

        function test_right_data() {
            return [ { "tag": "right", "alignment": Text.AlignRight },
                     { "tag": "centre", "alignment": Text.AlignHCenter } ]
        }
        function test_right(data) {
            var p = create({ "width": 500, "horizontalAlignment": data.alignment })
            compare(p.dots.x + p.dots.width, 500)
            compare(p.label.x + p.label.width + Theme.paddingSmall, p.dots.x)
        }

        function test_too_long() {
            var p = create({ "width": 200, "text": "A text that is much longer than the button is wide" })
            compare(p.label.x, 0)
            compare(p.dots.x + p.dots.width, 200)
            compare(p.label.width, 200 - Theme.paddingSmall - p.dots.width)
        }

        function test_press() {
            var p = create({ "width": 400, "height": 80 })
            spy.target = p.button
            spy.clear()
            compare(p.button.highlighted, false)
            compare(p.label.color, p.label.palette.secondaryColor)
            compare(p.dots.highlighted, false)
            fuzzyCompare(p.dots.opacity, 0.7, 0.001)

            mousePress(p.button, 100, 40)
            compare(p.button.highlighted, true)
            compare(p.label.color, p.label.palette.secondaryHighlightColor)
            compare(p.dots.highlighted, true)
            compare(p.dots.opacity, 1)

            // The finger leaves it.
            mouseMove(p.button, 100, 200)
            compare(p.button.highlighted, false)
            mouseMove(p.button, 100, 40)
            mouseRelease(p.button, 100, 40)
            compare(p.button.highlighted, false)
            compare(spy.count, 1)
        }
    }
}
