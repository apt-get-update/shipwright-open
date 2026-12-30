// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode: the Lipstick window properties an app window carries follow
// ApplicationWindow's properties (plugin/cpp/shellclient.cpp,
// ApplicationWindow.qml).
import QtQuick
import QtQuick.Window
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectWindowProperties"
    when: windowShown
    width: 200
    height: 300

    ApplicationWindow {
        id: app
        anchors.fill: parent
        cover: null // none: the default cover is tst_app_windowcover.qml's
    }

    function prop(name) {
        return Shell.lipstickProperty(test.Window.window, name)
    }

    function initTestCase() {
        verify(test.Window.window)
        tryVerify(function() { return prop("WINID") > 0 })
    }

    function test_backgroundVisible() {
        compare(prop("BACKGROUND_VISIBLE"), true)
        app._backgroundVisible = false
        compare(prop("BACKGROUND_VISIBLE"), false)
        app._backgroundVisible = true
        compare(prop("BACKGROUND_VISIBLE"), true)
    }

    function test_haveCover() {
        // No cover: Lipstick is told not to expect a cover window.
        compare(prop("SAILFISH_HAVE_COVER"), false)
        app._haveCoverHint = true
        compare(prop("SAILFISH_HAVE_COVER"), true)
        app._haveCoverHint = false
        compare(prop("SAILFISH_HAVE_COVER"), false)
    }

    function test_backgroundRect() {
        // Empty: not sent.
        compare(prop("BACKGROUND_RECT"), undefined)
        app._backgroundRect = Qt.rect(0, 10, 200, 0)
        compare(prop("BACKGROUND_RECT"), undefined)
        app._backgroundRect = Qt.rect(0, 10, 200, 100)
        compare(prop("BACKGROUND_RECT"), Qt.rect(0, 10, 200, 100))
    }

    function test_opaqueRegion() {
        var win = test.Window.window
        app._backgroundRect = Qt.rect(-5, 10, 200, 100)
        app._opaque = false
        compare(Shell.opaqueRect(win), Qt.rect(0, 0, 0, 0))
        app._opaque = true
        // x/y clamped to >= 0.
        compare(Shell.opaqueRect(win), Qt.rect(0, 10, 200, 100))
        app._opaque = false
        compare(Shell.opaqueRect(win), Qt.rect(0, 0, 0, 0))
    }

    function test_windowOpacity() {
        // Sent as a number, Lipstick fades the surface (Silica's
        // WINDOW_OPACITY); the app does not fade its content for it too.
        compare(prop("WINDOW_OPACITY"), 1.0)
        app._windowOpacity = 0.25
        compare(prop("WINDOW_OPACITY"), 0.25)
        compare(app.contentItem.parent.opacity, 1.0)
        app._windowOpacity = 1.0
        compare(prop("WINDOW_OPACITY"), 1.0)
    }

    function test_zcategorySilica() {
        // Only a window whose cover is the primary Lipstick window says
        // CATEGORY=silica; by default no CATEGORY at all.
        compare(app._coverIsPrimaryWindow, false)
        compare(prop("CATEGORY"), undefined)
        app._coverIsPrimaryWindow = true
        compare(prop("CATEGORY"), "silica")
    }
}
