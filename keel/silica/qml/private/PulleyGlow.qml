// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: BSD-3-Clause
//
// PulleyGlow (private, Keel's): the line of light at the edge of a pulley menu
// in Silica 1.1's look, pulsing while the menu is busy. The values are those of
// the Patchmanager patch "Return old pulley menu" (Ancelad, nephros), whose
// look the menus follow (Config._keelOldPulley).
import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

GlassItem {
    id: glow

    property bool busy

    height: 2 * Theme.paddingLarge
    radius: 0.7
    falloffRadius: 0.2
    brightness: 1.0

    Behavior on falloffRadius {
        NumberAnimation { duration: glow.busy ? 450 : 50; easing.type: Easing.InOutQuad }
    }
    Behavior on brightness {
        NumberAnimation { duration: glow.busy ? 450 : 50; easing.type: Easing.InOutQuad }
    }
    Timer {
        running: glow.busy && Qt.application.active
        interval: 500
        repeat: true
        onRunningChanged: {
            glow.brightness = 1.0
            glow.falloffRadius = 0.2
        }
        onTriggered: {
            glow.falloffRadius = glow.falloffRadius < 0.09 ? 0.3 : 0.075
            glow.brightness = glow.brightness < 0.5 ? 1.0 : 0.4
        }
    }
}
