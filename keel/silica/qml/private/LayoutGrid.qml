// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// LayoutGrid (Sailfish.Silica.private): guide lines over the app for
// designers, for the ApplicationWindow to put over an app when
// Config.layoutGrid is set. As in Silica: as big as the app's content and
// turned with it, a line below the page header, one through each middle and
// one at each page margin.
import QtQuick
import Sailfish.Silica 1.0

SilicaItem {
    id: root

    property color color: palette.highlightColor
    property int orientation: __silica_applicationwindow_instance.pageStack.currentOrientation
    readonly property bool isLandscape: (orientation & Orientation.LandscapeMask) !== 0

    readonly property Item _content: __silica_applicationwindow_instance._rotatingItem
    readonly property int _lineWidth: Math.round(Theme.paddingSmall / 3)

    z: 1000
    anchors.centerIn: parent
    width: _content.width
    height: _content.height
    rotation: _content.rotation

    Rectangle {
        objectName: "header"
        y: root.isLandscape ? Theme.itemSizeSmall : Theme.itemSizeLarge
        width: parent.width
        height: root._lineWidth
        color: root.color
        opacity: Theme.opacityLow
    }
    Rectangle {
        objectName: "verticalMiddle"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root._lineWidth
        color: root.color
        opacity: Theme.opacityLow
    }
    Rectangle {
        objectName: "horizontalMiddle"
        anchors.horizontalCenter: parent.horizontalCenter
        width: root._lineWidth
        height: parent.height
        color: root.color
        opacity: Theme.opacityLow
    }
    Rectangle {
        objectName: "leftMargin"
        x: Theme.horizontalPageMargin
        width: root._lineWidth
        height: parent.height
        color: root.color
        opacity: Theme.opacityHigh
    }
    Rectangle {
        objectName: "rightMargin"
        x: parent.width - Theme.horizontalPageMargin - width
        width: root._lineWidth
        height: parent.height
        color: root.color
        opacity: Theme.opacityHigh
    }
}
