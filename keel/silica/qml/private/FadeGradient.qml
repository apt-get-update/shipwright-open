// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// FadeGradient (Sailfish.Silica.private): the shade behind a toolbar laid
// over a picture. As in Silica: a vertical gradient of `color` (its alpha is
// replaced), `fadeOpacity` strong at the bottom, or at the top when
// `topDown`, and still so a fifth of the height further in, then straight
// down to nothing at the other side.
import QtQuick
import Sailfish.Silica 1.0

Rectangle {
    id: root

    property real fadeOpacity: Theme.opacityHigh
    property bool topDown

    color: "black"
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: Theme.rgba(root.color, root.topDown ? root.fadeOpacity : 0.0)
        }
        GradientStop {
            position: root.topDown ? 0.2 : 0.8
            color: Theme.rgba(root.color, root.fadeOpacity)
        }
        GradientStop {
            position: 1.0
            color: Theme.rgba(root.color, root.topDown ? 0.0 : root.fadeOpacity)
        }
    }
}
