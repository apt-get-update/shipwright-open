// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Cover as a Silica item (palette, highlighted), its tryResize() and
// requestResize(), and CoverActionList's actions and trigger(), as Silica's.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property var log: []

    Cover {
        id: plain
        Label { id: plainLabel; text: "on the cover" }
        onAllowResizeChanged: root.log.push("allowResize " + allowResize)
    }

    CoverBackground {
        id: background
        CoverPlaceholder { id: placeholder; text: "app" }
        CoverActionList {
            id: list
            CoverAction { id: first; iconSource: "image://theme/icon-cover-next"; onTriggered: root.log.push("first") }
            CoverAction { id: second; onTriggered: root.log.push("second") }
        }
    }

    Connections {
        target: plain
        ignoreUnknownSignals: true
        function onRequestResize(w, h) { root.log.push("request " + w + "x" + h) }
    }

    SignalSpy { id: windowSpy; target: plain; signalName: "applicationWindowChanged" }

    TestCase {
        name: "AppCover"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            root.log = []
        }

        function test_palette_data() {
            return [
                { tag: "Cover", item: plain },
                { tag: "CoverBackground", item: background }
            ]
        }
        function test_palette(data) {
            var names = ["primaryColor", "secondaryColor", "highlightColor", "secondaryHighlightColor",
                         "highlightBackgroundColor", "highlightDimmerColor", "errorColor"]
            for (var i = 0; i < names.length; ++i) {
                verify(data.item.palette[names[i]] !== undefined, names[i] + " is defined")
                compare(String(data.item.palette[names[i]]), String(Theme[names[i]]), names[i])
            }
            verify(data.item.palette.colorScheme !== undefined)
            compare(data.item.palette.colorScheme, Theme.colorScheme)
        }

        // A colour set on the cover's palette is its items' too.
        function test_paletteIsInherited() {
            plain.palette.primaryColor = "#ff0000"
            compare(String(plainLabel.palette.primaryColor), "#ff0000")
            compare(String(plainLabel.color), "#ff0000")
            plain.palette.primaryColor = undefined
            compare(String(plain.palette.primaryColor), String(Theme.primaryColor))
            compare(String(plainLabel.color), String(Theme.primaryColor))
        }

        function test_highlighted() {
            verify(plain.highlighted !== undefined)
            compare(plain.highlighted, false)
            plain.highlighted = true
            compare(plain.highlighted, true)
            compare(plainLabel.highlighted, true)
            plain.highlighted = undefined // reset
            compare(plain.highlighted, false)
        }

        function test_tryResize() {
            compare(plain.allowResize, false)
            plain.tryResize(100, 160, true)
            compare(plain.allowResize, true)
            // allowResize first, then the request.
            compare(root.log, ["allowResize true", "request 100x160"])
            root.log = []
            // The flag unchanged: only the request.
            plain.tryResize(200, 320, true)
            compare(root.log, ["request 200x320"])
            root.log = []
            plain.tryResize(200, 320, false)
            compare(root.log, ["allowResize false", "request 200x320"])
        }

        function test_applicationWindowChanged() {
            verify(windowSpy.valid)
        }

        function test_actions() {
            verify(list.actions !== undefined)
            compare(list.actions.length, 2)
            compare(list.actions[0], first)
            compare(list.actions[1], second)
            compare(background._actions.length, 2)
        }

        function test_trigger() {
            list.trigger(1)
            compare(root.log, ["second"])
            list.trigger(0)
            compare(root.log, ["second", "first"])
            // Out of range: nothing.
            list.trigger(2)
            list.trigger(-1)
            compare(root.log, ["second", "first"])
        }

        function test_windowReset() {
            compare(list.window, null)
            list.window = root
            compare(list.window, root)
            list.window = undefined
            compare(list.window, null)
        }
    }
}
