// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode: BACKGROUND_ATTRIBUTES, the JSON of the background attributes
// the app set explicitly (palette.colorScheme, background.color as
// #AARRGGBB, background.material), rebuilt when one changes and sent with
// the next polish (ApplicationWindow.qml, ApplicationBackground).
import QtQuick
import QtQuick.Window
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectBackgroundAttributes"
    when: windowShown
    width: 200
    height: 300

    ApplicationWindow {
        id: app
        anchors.fill: parent
    }

    function prop() {
        return Shell.lipstickProperty(test.Window.window, "BACKGROUND_ATTRIBUTES")
    }
    function attributes() {
        var p = prop()
        return p ? JSON.parse(p) : null
    }

    function initTestCase() {
        tryVerify(function() { return Shell.lipstickProperty(test.Window.window, "WINID") > 0 })
    }

    function test_1_nothing_set_nothing_sent() {
        wait(0)
        compare(prop(), undefined)
    }

    function test_2_explicit_keys() {
        app.background.material = "metal"
        // Sent on polish, not at once.
        compare(prop(), undefined)
        tryVerify(function() { return prop() !== undefined })
        compare(attributes(), { "backgroundMaterial": "metal" })

        app.background.color = Qt.rgba(0x11 / 255, 0x22 / 255, 0x33 / 255, 0x80 / 255)
        tryVerify(function() { return attributes().color === "#80112233" })
        compare(attributes(), { "backgroundMaterial": "metal", "color": "#80112233" })

        app.palette.colorScheme = Theme.DarkOnLight
        tryVerify(function() { return attributes().colorScheme === Theme.DarkOnLight })
        compare(attributes(), { "backgroundMaterial": "metal", "color": "#80112233",
                                "colorScheme": Theme.DarkOnLight })
    }

    // Reset restores the default and drops the key; no key left: null.
    function test_3_reset() {
        app.background.material = undefined
        compare(app.background.material, "glass")
        tryVerify(function() { return attributes() && attributes().backgroundMaterial === undefined })
        app.background.color = undefined
        app.palette.colorScheme = undefined
        tryVerify(function() { return prop() === undefined || prop() === null })
    }

    // The default value written from QML is explicit too.
    function test_4_explicit_default_value() {
        app.background.material = "glass"
        tryVerify(function() { return attributes() && attributes().backgroundMaterial === "glass" })
        app.background.material = undefined
        tryVerify(function() { return prop() === undefined || prop() === null })
    }
}
