// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ZoomableFlickable (Sailfish.Silica.private): a flickable whose content is
// zoomed with a pinch and may be turned (an image viewer's base). As in Silica:
//  - the children go into the content item, which is `implicitContentWidth` x
//    `implicitContentHeight` times `zoom`, centred and turned by
//    `contentRotation`;
//  - until the user zooms in, `zoom` follows `fittedZoom` (the content just
//    fits, but is enlarged no more than `maximumZoom`) and a swipe is left to
//    what is around the flickable;
//  - zoomed in it scrolls, but a drag against an edge the content already
//    touches is left to what is around it too (`_dragDetector`).
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

SilicaFlickable {
    id: root

    default property alias rotatingItem: contentArea.data
    property alias scrollDecoratorColor: scrollDecorator.color
    property alias _dragDetector: detector

    property bool zoomed
    property bool zoomEnabled: true
    property bool viewMoving
    property real zoom
    property real minimumZoom: fittedZoom
    property real maximumZoom: 2.5
    property real implicitFittedZoom: _implicitContentWidth > 0 && _implicitContentHeight > 0
                                      ? Math.min(maximumZoom, width / _implicitContentWidth,
                                                 height / _implicitContentHeight)
                                      : 1.0
    property real fittedZoom: implicitFittedZoom

    property real contentRotation
    property bool transpose: contentRotation % 180 !== 0
    // The axis that limits the zoom.
    property int fit: width < height ? Qt.Horizontal : Qt.Vertical

    property int minimumContentWidth: width
    property int minimumContentHeight: height
    // The content's natural size, before and after it is turned.
    property real implicitContentWidth: width
    property real implicitContentHeight: height
    property real _implicitContentWidth: transpose ? implicitContentHeight : implicitContentWidth
    property real _implicitContentHeight: transpose ? implicitContentWidth : implicitContentHeight

    readonly property bool _dragUnused: detector.horizontalDragUnused || detector.verticalDragUnused
    // A user of the type that has a `page` gets its page stack linked: the
    // swipe the flickable leaves goes on as the page's back navigation.
    readonly property QtObject _linkedPageStack: visible && root["page"] && typeof pageStack !== "undefined"
                                                 ? pageStack : null

    signal aboutToZoom()
    signal zoomFinished()

    function resetZoom(): void {
        if (zoomed) {
            zoom = fittedZoom
            zoomed = false
        }
    }

    function zoomOut(): void {
        zoomOutAnimation.start()
    }

    // `centre` and `previousCentre`: the pinch's, in the content.
    function zoomIn(factor, centre, previousCentre) {
        aboutToZoom()

        var oldWidth = contentWidth
        var oldHeight = contentHeight
        var naturalSize = fit === Qt.Horizontal ? _implicitContentWidth : _implicitContentHeight
        var size = naturalSize * zoom * factor
        if (size <= naturalSize * minimumZoom) {
            zoom = minimumZoom
            return
        }
        zoom = Math.min(size, naturalSize * maximumZoom) / naturalSize

        contentX += previousCentre.x - centre.x
        contentY += previousCentre.y - centre.y

        // Keep the point under the fingers there.
        if (contentWidth > width)
            contentX += (contentWidth - oldWidth) * previousCentre.x / oldWidth
        if (contentHeight > height)
            contentY += (contentHeight - oldHeight) * previousCentre.y / oldHeight

        zoomed = true
    }

    pressDelay: 0 // a delay would keep the touches from the pinch
    flickableDirection: Flickable.HorizontalAndVerticalFlick
    enabled: !zoomOutAnimation.running
    interactive: !_dragUnused
                 && (zoomed || topMargin > 0 || bottomMargin > 0 || leftMargin > 0 || rightMargin > 0)
    contentWidth: Math.max(minimumContentWidth, transpose ? contentArea.height : contentArea.width)
    contentHeight: Math.max(minimumContentHeight, transpose ? contentArea.width : contentArea.height)

    onViewMovingChanged: {
        if (!viewMoving)
            detector.reset()
    }
    Component.onDestruction: {
        if (!visible && root["page"] && typeof pageStack !== "undefined" && pageStack)
            pageStack._noGrabbing = false
    }

    Binding {
        target: root
        property: "zoom"
        value: root.fittedZoom
        when: !root.zoomed
        restoreMode: Binding.RestoreNone
    }

    Binding {
        target: root._linkedPageStack
        property: "_noGrabbing"
        value: root._dragUnused
        when: !!root._linkedPageStack
        restoreMode: Binding.RestoreNone
    }

    Connections {
        target: root._linkedPageStack
        function onDragInProgressChanged() {
            var stack = root._linkedPageStack
            if (stack.dragInProgress && stack._noGrabbing)
                stack._grabMouse()
        }
    }

    ParallelAnimation {
        id: zoomOutAnimation

        NumberAnimation {
            target: root
            property: "zoom"
            to: root.fittedZoom
            duration: 200
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            properties: "contentX,contentY"
            to: 0
            duration: 200
            easing.type: Easing.InOutQuad
        }
        onStopped: root.zoomed = false
    }

    PinchArea {
        width: root.contentWidth
        height: root.contentHeight
        enabled: root._implicitContentWidth > 0 && root._implicitContentHeight > 0

        onPinchUpdated: (pinch) => {
            if (root.zoomEnabled && !root.viewMoving && root.minimumZoom !== root.maximumZoom)
                root.zoomIn(1.0 + pinch.scale - pinch.previousScale, pinch.center, pinch.previousCenter)
        }
        onPinchFinished: {
            root.zoomFinished()
            root.returnToBounds()
        }

        // Over the pinch area, so that it takes a single finger: one that
        // lands on the bare PinchArea is stolen by the outermost of nested
        // flickables in Qt 6, a pager around this one.
        DragDetectorItem {
            id: detector

            anchors.fill: parent
            flickable: root

            Item {
                id: contentArea

                anchors.centerIn: parent
                width: Math.ceil(root.implicitContentWidth * root.zoom)
                height: Math.ceil(root.implicitContentHeight * root.zoom)
                rotation: root.contentRotation
            }
        }
    }

    ScrollDecorator {
        id: scrollDecorator
        flickable: root
    }
}
