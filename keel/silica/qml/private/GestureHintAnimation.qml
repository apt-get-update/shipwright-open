// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GestureHintAnimation (private): the wiggle that hints at a swipe, used as a
// property value source (`GestureHintAnimation on x`) by Silica's BSD
// private/SwipeItem.qml, or with `target` and `property`. Silica's own file
// is not open (no BSD header in sailfishsilica-qt5 1.2.156); Keel's
// own implementation: left, right and back within 600 ms, for ever.
// Stopping finishes the running cycle, so the value always ends at 0.
import QtQuick
import Sailfish.Silica 1.0

SequentialAnimation {
    id: root

    property Item target
    property string property
    property int amplitude: Theme.paddingSmall

    loops: Animation.Infinite
    alwaysRunToEnd: true

    NumberAnimation {
        target: root.target
        property: root.property
        from: 0
        to: -root.amplitude
        duration: 150
        easing.type: Easing.OutQuad
    }
    NumberAnimation {
        target: root.target
        property: root.property
        from: -root.amplitude
        to: root.amplitude
        duration: 300
        easing.type: Easing.InOutQuad
    }
    NumberAnimation {
        target: root.target
        property: root.property
        from: root.amplitude
        to: 0
        duration: 150
        easing.type: Easing.InQuad
    }
}
