// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// HighlightImageBase (Sailfish.Silica.private): the base of Silica's BSD
// Icon.qml and HighlightImage.qml (names inferred from them). The image, its
// `palette`, `highlighted`, `color`, `highlightColor`, `colorWeight`,
// `monochromeWeight` and Silica's tint blend are native
// (plugin/cpp/private/highlightimage.h): tinted while highlighted (in
// highlightColor) or once color is set (in color; undefined resets it).
// Keel's addition: in a light ambience an untinted theme icon is drawn in the
// palette's primary colour if it is monochrome ("<id>?mono=<color>", Keel's
// theme image provider), as Sailfish's white monochrome icons are on a light
// ambience (HighlightImage, IconTextSwitch).
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

SilicaHighlightImage {
    id: image

    readonly property string _keelBase: source.toString()
    readonly property bool _keelLightAuto: !_keelTinted && palette.colorScheme === Theme.DarkOnLight
                                           && _keelBase.indexOf("image://theme/") === 0
                                           && _keelBase.indexOf("?") < 0

    // Qt 6 resolves a relative source against this file; resolve it against
    // the app's file that set it (Keel's own).
    onSourceChanged: KeelUrlResolver.fixSourceForControl(image)

    Image {
        anchors.fill: parent
        visible: image._keelLightAuto && status === Image.Ready
        source: image._keelLightAuto ? image._keelBase + "?mono=" + image.palette.primaryColor : ""
        sourceSize: image.sourceSize
        fillMode: image.fillMode
        horizontalAlignment: image.horizontalAlignment
        verticalAlignment: image.verticalAlignment
        asynchronous: image.asynchronous
        smooth: image.smooth
        mirror: image.mirror
    }
}
