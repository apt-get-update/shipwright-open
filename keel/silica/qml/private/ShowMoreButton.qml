// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ShowMoreButton (Sailfish.Silica.private): a small text with three dots
// behind it, for a card that can show more. As in Silica: the text and the
// dots start at the left edge with `horizontalAlignment` AlignLeft, else
// they end at the right edge; the button is as big as the two, and a text
// too long for it fades out.
import QtQuick
import Sailfish.Silica 1.0

MouseArea {
    id: root

    //% "Show more"
    readonly property string _translated: qsTrId("components-bt-show_more")
    // English where the system has no Silica catalogue (the id comes back).
    property string defaultText: _translated === "components-bt-show_more" ? "Show more" : _translated
    property string text: defaultText
    property bool highlighted: containsMouse
    property alias horizontalAlignment: label.horizontalAlignment

    implicitWidth: label.implicitWidth + Theme.paddingSmall + dots.width
    implicitHeight: label.implicitHeight

    Label {
        id: label

        x: horizontalAlignment === Text.AlignLeft ? 0 : dots.x - Theme.paddingSmall - width
        width: Math.max(0, Math.min(implicitWidth, root.width - Theme.paddingSmall - dots.width))
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        font.pixelSize: Theme.fontSizeExtraSmall
        truncationMode: TruncationMode.Fade
        color: root.highlighted ? palette.secondaryHighlightColor : palette.secondaryColor
    }

    Icon {
        id: dots

        x: label.horizontalAlignment === Text.AlignLeft ? label.width + Theme.paddingSmall : root.width - width
        width: Theme.iconSizeSmallPlus
        height: width
        anchors.verticalCenter: label.verticalCenter
        source: "image://theme/icon-lock-more"
        highlighted: root.highlighted
        opacity: root.highlighted ? 1.0 : 0.7
    }
}
