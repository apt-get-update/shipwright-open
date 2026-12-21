// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ColorBackground (Sailfish.Silica.Background): a filled background with
// `color`, `radius` and `roundedCorners` (Corners flags; default all).
// Names from Silica's BSD QML (RemorseBase, Scrollbar, BannerBackground);
// Silica's own file is proprietary. Keel's clean-room stand-in: one
// rectangle whose corners in `roundedCorners` have `radius` and the others
// none, so each pixel is covered once (the background spec,
// design/silica-spec/6-background-gpu.adoc, section 3: a translucent colour
// or item shows no darker corners), with the SilicaItem `highlighted` and
// `palette` the BSD QML reads.
pragma ComponentBehavior: Bound
import QtQuick
import Sailfish.Silica.private 1.0

Item {
    id: root

    readonly property bool __keel_silica_style: true
    property bool highlighted: palette._parentHighlighted
    /*override*/ readonly property Palette palette: Palette {}

    property color color
    property real radius
    property int roundedCorners: Corners.All

    Rectangle {
        anchors.fill: parent
        color: root.color
        topLeftRadius: root.roundedCorners & Corners.TopLeft ? root.radius : 0
        topRightRadius: root.roundedCorners & Corners.TopRight ? root.radius : 0
        bottomRightRadius: root.roundedCorners & Corners.BottomRight ? root.radius : 0
        bottomLeftRadius: root.roundedCorners & Corners.BottomLeft ? root.radius : 0
    }
}
