// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A wallpaper for tst_wallpaperloader.qml that reports Loading to its
// AnimatedLoader until `ready` is set, as a picture still decoding does.
import QtQuick
import Sailfish.Silica.private 1.0

Rectangle {
    property url imageUrl
    property string wallpaperFilter
    property bool ready: false
    readonly property bool loaderAsynchronous: AnimatedLoader.asynchronous

    width: 30
    height: 30
    color: "yellow"
    AnimatedLoader.status: ready ? AnimatedLoader.Ready : AnimatedLoader.Loading
}
