// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WindowGestureOverride (Sailfish.Silica.private): while `active`, the
// system's edge swipes (home, close, events) are off for the window this item
// is in. As in Silica: the window gets
// Qt.WindowOverridesSystemGestures, which Lipstick gets with the window's
// flags (keel/sailfishapp/waylandshell); its other flags stay.
//  - the flag follows `active` and is set or removed again when the item
//    enters a window, also when someone else had set it: overrides are not
//    counted;
//  - the last window is kept when the item leaves it;
//  - a flag that is already there gives a warning;
//  - an override that goes away while active gives the swipes back.
import QtQuick
import QtQuick.Window as QtWindow

Item {
    id: root

    property bool active

    readonly property QtObject _itemWindow: QtWindow.Window.window
    property QtObject _window

    function activate(): void {
        active = true
    }
    function reset(): void {
        active = false
    }

    function _update(): void {
        if (!_window)
            return
        if (active) {
            if (_window.flags & Qt.WindowOverridesSystemGestures)
                console.warn("WindowGestureOverride: system gestures are already disabled, a race is likely")
            _window.flags |= Qt.WindowOverridesSystemGestures
        } else {
            _window.flags &= ~Qt.WindowOverridesSystemGestures
        }
    }

    on_ItemWindowChanged: {
        if (_itemWindow) {
            _window = _itemWindow
            _update()
        }
    }
    onActiveChanged: _update()
    Component.onDestruction: reset()
}
