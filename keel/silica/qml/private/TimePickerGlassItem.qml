// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TimePickerGlassItem (private): the glowing dot on a TimePicker track.
// Silica's own file is not open (no BSD header in sailfishsilica-qt5
// 1.2.156); Keel's own implementation: a GlassItem of its default size
// that its parent centres, moved out to `rotationRadius` at `value` steps of
// `stepCount` per turn, clockwise from the top. `value` itself moves at
// `velocity` steps per second, so during a move it reads as the position on
// the way: TimePicker lets the dot run to the finger, then has it follow.
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

GlassItem {
    id: root

    property real value
    property int stepCount: 12
    property int rotationRadius
    property real velocity: 30
    property bool animationEnabled: true
    property bool moving

    readonly property bool _lightOnDark: palette.colorScheme === Theme.LightOnDark
    readonly property real _angle: stepCount > 0 ? 2 * Math.PI * (value % stepCount) / stepCount : 0

    radius: _lightOnDark ? 0.25 : 0.22
    falloffRadius: _lightOnDark ? 0.22 : 0.20
    color: !highlighted ? Theme.lightPrimaryColor
                        : _lightOnDark ? palette.highlightColor : palette.highlightDimmerColor
    backgroundColor: _lightOnDark ? "transparent" : palette.highlightDimmerColor

    transform: Translate {
        x: root.rotationRadius * Math.sin(root._angle)
        y: -root.rotationRadius * Math.cos(root._angle)
    }

    Behavior on value {
        enabled: root.animationEnabled && !root.moving
        SmoothedAnimation { velocity: root.velocity }
    }
}
