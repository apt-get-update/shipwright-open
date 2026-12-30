// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WindowGestureOverride (Sailfish.Silica.private): the window flag that
// turns the system's edge swipes off (Lipstick gets it with the window's
// flags): when it is set and removed, for which window, and the warning.
import QtQuick
import QtQuick.Window as QtWindow
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 200
    height: 200

    Component {
        id: component
        WindowGestureOverride {}
    }
    Component {
        id: windowComponent
        QtWindow.Window { width: 100; height: 100 }
    }

    TestCase {
        name: "MissingWindowGestureOverride"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
        }

        function overridden(window) {
            verify(window)
            verify(window.flags !== undefined)
            return (window.flags & Qt.WindowOverridesSystemGestures) !== 0
        }
        function createWindow(flags) {
            var window = createTemporaryObject(windowComponent, null, { "flags": flags })
            verify(window)
            return window
        }

        function test_active() {
            var window = createWindow(Qt.Window | Qt.WindowStaysOnTopHint)
            var item = createTemporaryObject(component, window.contentItem)
            verify(item)
            compare(item.active, false)
            compare(overridden(window), false)

            item.activate()
            compare(item.active, true)
            compare(overridden(window), true)
            verify(window.flags & Qt.WindowStaysOnTopHint, "the other flags stay")

            item.reset()
            compare(item.active, false)
            compare(overridden(window), false)
            verify(window.flags & Qt.WindowStaysOnTopHint, "the other flags stay")

            item.active = true
            compare(overridden(window), true)
        }

        function test_created_active() {
            var window = createWindow(Qt.Window)
            var item = createTemporaryObject(component, window.contentItem, { "active": true })
            verify(item)
            compare(overridden(window), true)
        }

        function test_enters_a_window() {
            var window = createWindow(Qt.Window)
            var item = createTemporaryObject(component, null, { "active": true })
            verify(item)
            compare(overridden(window), false)
            item.parent = window.contentItem
            compare(overridden(window), true)
        }

        // Not counted: an inactive override takes someone else's flag away.
        function test_enters_a_window_inactive() {
            var window = createWindow(Qt.Window | Qt.WindowOverridesSystemGestures)
            compare(overridden(window), true)
            var item = createTemporaryObject(component, window.contentItem)
            verify(item)
            compare(overridden(window), false)
        }

        function test_already_disabled() {
            var window = createWindow(Qt.Window | Qt.WindowOverridesSystemGestures)
            ignoreWarning(/system gestures are already disabled/)
            var item = createTemporaryObject(component, window.contentItem, { "active": true })
            verify(item)
            compare(overridden(window), true)
        }

        function test_keeps_the_window_it_left() {
            var window = createWindow(Qt.Window)
            var item = createTemporaryObject(component, window.contentItem, { "active": true })
            verify(item)
            item.parent = null
            compare(overridden(window), true)
            item.reset()
            compare(overridden(window), false)
        }

        function test_destroyed() {
            var window = createWindow(Qt.Window)
            var item = component.createObject(window.contentItem, { "active": true })
            verify(item)
            compare(overridden(window), true)
            item.destroy()
            tryVerify(function() { return !overridden(window) })
        }
    }
}
