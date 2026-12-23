// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode: the cover window's Lipstick properties, as Silica's cover
// window writes them. Normally CATEGORY=cover; when the app's cover is the
// primary Lipstick window (ApplicationWindow._coverIsPrimaryWindow),
// CATEGORY=silica-cover, SAILFISH_COVER_WINDOW links the cover itself and
// SAILFISH_APPLICATION_WINDOW links the app window.
import QtQuick
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectCoverPrimary"
    when: windowShown
    width: 200
    height: 300

    ApplicationWindow {
        id: app
        anchors.fill: parent
        cover: Component { Cover {} }
    }

    function coverProp(name) {
        return Shell.lipstickProperty(app._coverWindow, name)
    }

    function initTestCase() {
        verify(Shell.coverEnabled)
        tryVerify(function() { return Shell.lipstickProperty(test.Window.window, "WINID") > 0 })
        app._coverWanted = true
        tryVerify(function() { return app._coverWindow && coverProp("WINID") > 0 })
    }

    function test_1_normal() {
        compare(app._coverIsPrimaryWindow, false)
        compare(coverProp("CATEGORY"), "cover")
        compare(coverProp("SAILFISH_APPLICATION_WINDOW"), undefined)
    }

    function test_2_primary() {
        app._coverIsPrimaryWindow = true
        compare(coverProp("CATEGORY"), "silica-cover")
        compare(coverProp("SAILFISH_COVER_WINDOW"), "__winref:" + coverProp("WINID"))
        compare(coverProp("SAILFISH_APPLICATION_WINDOW"),
                "__winref:" + Shell.lipstickProperty(test.Window.window, "WINID"))
        // The app window: CATEGORY=silica.
        compare(Shell.lipstickProperty(test.Window.window, "CATEGORY"), "silica")
    }

    function test_3_back_to_normal() {
        app._coverIsPrimaryWindow = false
        compare(coverProp("CATEGORY"), "cover")
    }
}
