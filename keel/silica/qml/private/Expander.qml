// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Expander (private): a box that shows the top of its content with a fade
// and a "more" icon, and opens on a tap (sailfish-components-webview's link
// menu). Silica's own file is not open (no BSD header in sailfishsilica-qt5
// 1.2.156); Keel's own implementation. Its children are inside the
// tap area, so a button or link among them gets its press first.
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S // Silica's Screen (an unqualified Screen is Qt Quick's)

SilicaControl {
    id: root

    property bool open
    property bool _open
    property int horizontalMargin: Theme.horizontalPageMargin
    property int bottomMargin
    property int collapsedHeight
    property int expandedHeight
    property bool expandOnClick: true
    readonly property bool expandable: expandedHeight > collapsedHeight
    default property alias children: contentArea.data

    property bool _animateHeight

    signal clicked

    width: parent ? parent.width : S.Screen.width
    height: _open ? expandedHeight : collapsedHeight
    highlighted: contentArea.pressed && contentArea.containsMouse

    // Only opening and closing are animated, not a change of the heights.
    onOpenChanged: {
        _animateHeight = true
        _open = open
        _animateHeight = false
    }
    Behavior on height {
        enabled: root._animateHeight
        NumberAnimation {
            duration: root.expandedHeight > S.Screen.height ? 400 : 200
            easing.type: Easing.InOutQuad
        }
    }

    MouseArea {
        id: contentArea

        width: parent.width
        height: parent.height - root.bottomMargin
        enabled: root.expandable
        // The software scene graph draws no ramp, which else cuts off what is below.
        clip: ramp.enabled && !ramp._keelShaders
        onClicked: {
            root.clicked()
            if (root.expandOnClick)
                root.open = !root.open
        }
    }

    OpacityRampEffect {
        id: ramp

        sourceItem: contentArea
        enabled: root.expandable && root.height < root.expandedHeight
        direction: OpacityRamp.TopToBottom
        offset: 0.5
        // Flattens while the box opens.
        slope: 2 * Math.min(1, (root.expandedHeight - root.height)
                               / Math.max(1, root.expandedHeight - root.collapsedHeight))
    }

    Icon {
        anchors {
            right: parent.right
            rightMargin: root.horizontalMargin
            bottom: parent.bottom
            bottomMargin: Theme.paddingSmall
        }
        source: "image://theme/icon-lock-more"
        opacity: root.expandable ? 1.0 : 0.0
        Behavior on opacity { FadeAnimation {} }
    }
}
