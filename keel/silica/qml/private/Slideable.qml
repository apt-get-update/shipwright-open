// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Slideable (Sailfish.Silica.private): pages that slide in from the side,
// where each page names its own neighbours (Slide.forward, Slide.backward).
// The state is SlideableBase's (plugin/cpp/private/slideable.h); this moves
// the pages. As in Silica:
//  - a drag along `flow` moves the current page, with the neighbour on the
//    side that opens (`createAdjacentItem` asks for a missing one) attached
//    to its edge; at the first and the last page it only counts as
//    `overshoot`;
//  - released `switchThreshold` or further out, the neighbour becomes the
//    current page, else the page goes back: the distance decides, not the
//    speed;
//  - setCurrentItem(item, animate, direction) changes the page from code; a
//    page asked for while another slides in waits for the end of the slide;
//  - at the end of a slide the page that left is hidden, its Slide emits
//    cleanup(), and the current page gets the focus.
// Pages written inside go into `contentItem`; one made in code must have it
// as its parent, for the drags that begin on the page.
import QtQuick
import Sailfish.Silica 1.0 as KeelSilica
import Sailfish.Silica.private 1.0

SlideableBase {
    id: root

    property bool pan: true
    property bool panning
    readonly property bool moving: panning || slideAnimation.running
    property real absoluteProgress
    property real progress: _viewSize > 0 ? Math.abs(_position) / _viewSize : 0
    property real overshoot: {
        var slide = currentItem ? currentItem.Slide : null
        if (!slide)
            return 0
        if (_inverted ? slide.isFirst : slide.isLast)
            return Math.max(0, -absoluteProgress)
        if (_inverted ? slide.isLast : slide.isFirst)
            return Math.max(0, absoluteProgress)
        return 0
    }
    property real switchThreshold: KeelSilica.Screen.width / 6
    property int flickDuration: 300

    readonly property alias contentItem: pages
    property alias dragArea: mouseArea
    default property alias pannableItems: pages.data
    readonly property alias pannableParent: pages

    signal movementEnded()

    readonly property bool _vertical: flow === Slide.TopToBottom || flow === Slide.BottomToTop
    readonly property bool _inverted: flow === Slide.RightToLeft || flow === Slide.BottomToTop
    readonly property string _axis: _vertical ? "y" : "x"
    readonly property real _viewSize: _vertical ? height : width
    // The side the forward neighbour waits on: 1 right or below, -1 left or
    // above.
    readonly property int _forwardSide: _inverted ? -1 : 1
    // The current page's offset; below 0 the forward neighbour shows.
    readonly property real _position: currentItem ? (_vertical ? currentItem.y : currentItem.x) * _forwardSide : 0
    // The way the drag goes since it began (Slide.Forward or Backward).
    property int _direction: Slide.NoDirection
    // The page to slide in once the running slide ends.
    property Item _waitingItem
    property int _waitingSide
    // The page a drag cut off on its way out, until it is hidden.
    property Item _leavingItem

    function setCurrentItem(item, animate, direction) {
        if (!animate || !currentItem) {
            if (panning)
                return
            _waitingItem = null
            slideAnimation.stop()
            var old = currentItem
            if (old && old !== item)
                old.visible = false
            currentItem = item
            if (item) {
                item.x = 0
                item.y = 0
                item.visible = true
                item.focus = true
            }
            if (old && old !== item)
                old.Slide.cleanup()
        } else if (item && item !== currentItem) {
            var side = _sideOf(item, direction)
            if (moving) {
                _waitingItem = item
                _waitingSide = side
            } else {
                _slideIn(item, side)
            }
        }
    }

    // Where `item` comes from: the direction is the way the content moves.
    function _sideOf(item: Item, direction: var): int {
        if (direction === Slide.Backward || direction === "left")
            return _forwardSide
        if (direction === Slide.Forward || direction === "right")
            return -_forwardSide
        return item === currentItem.Slide.forward ? _forwardSide : -_forwardSide
    }

    function _slideIn(item: Item, side: int): void {
        var old = currentItem
        item.x = _vertical ? 0 : side * width
        item.y = _vertical ? side * height : 0
        item.visible = true
        currentItem = item
        _alternateItem = old
        _slide(-side, Easing.InOutQuad)
    }

    // The current page to its place, the other one out on `side`.
    function _slide(side: int, easing: int): void {
        currentAnimation.easing.type = easing
        alternateAnimation.easing.type = easing
        currentAnimation.target = currentItem
        alternateAnimation.target = alternateItem
        alternateAnimation.to = side * _viewSize
        slideAnimation.start()
    }

    function _slideEnded(): void {
        var left = alternateItem
        if (left) {
            if (panning) {
                // The drag may have begun on this page, and the drag area
                // takes the pointer only after this: a page hidden now
                // would lose it for the drag as well.
                _leavingItem = left
                Qt.callLater(_hideLeavingItem)
            } else {
                left.visible = false
            }
            left.Slide.cleanup()
            _alternateItem = null
        }
        movementEnded()
        // A drag that stopped the slide keeps the waiting page waiting.
        if (panning)
            return
        if (_waitingItem) {
            var item = _waitingItem
            _waitingItem = null
            if (item !== currentItem) {
                _slideIn(item, _waitingSide)
                return
            }
        }
        if (currentItem)
            currentItem.focus = true
    }

    function _hideLeavingItem(): void {
        if (_leavingItem && _leavingItem !== currentItem && _leavingItem !== alternateItem)
            _leavingItem.visible = false
        _leavingItem = null
    }

    function _beginPan(): void {
        slideAnimation.stop()
        _direction = Slide.NoDirection
        _pan()
    }

    function _pan(): void {
        var page = currentItem
        if (!page)
            return
        var slide = page.Slide
        var atLowEnd = _inverted ? slide.isFirst : slide.isLast
        var atHighEnd = _inverted ? slide.isLast : slide.isFirst
        var low = _viewSize
        var high = _viewSize
        if (_vertical) {
            // As in Silica: the forward page's height for TopToBottom, the
            // backward page's for BottomToTop.
            var neighbour = _inverted ? slide.backward : slide.forward
            low = page.height
            high = neighbour ? Math.min(neighbour.height, height) : height
        }
        page[_axis] = Math.max(atLowEnd ? 0 : -low, Math.min(atHighEnd ? 0 : high, absoluteProgress))

        var direction = _position < 0 ? Slide.Forward : (_position > 0 ? Slide.Backward : _direction)
        if (direction !== _direction) {
            _direction = direction
            _openSide(direction)
        }
        _attachAlternate()
    }

    // The neighbour in `direction` becomes the alternate page.
    function _openSide(direction: int): void {
        var page = currentItem
        var slide = page.Slide
        var forward = direction === Slide.Forward
        var old = alternateItem
        if (old && old !== page && slide.forward !== slide.backward)
            old.visible = false
        if (!(forward ? slide.forward : slide.backward) && !(forward ? slide.isLast : slide.isFirst))
            createAdjacentItem(page, direction)
        var neighbour = forward ? slide.forward : slide.backward
        _alternateItem = neighbour
        if (neighbour)
            neighbour.visible = true
    }

    // Edge to edge with the current page, on the side that is open.
    function _attachAlternate(): void {
        var page = currentItem
        var other = alternateItem
        if (!other || _direction === Slide.NoDirection)
            return
        var after = (_direction === Slide.Forward) !== _inverted
        if (_vertical) {
            other.x = page.x
            other.y = after ? page.y + page.height : page.y - other.height
        } else {
            other.y = page.y
            other.x = after ? page.x + page.width : page.x - other.width
        }
    }

    function _endPan(): void {
        var page = currentItem
        if (!page)
            return
        var other = alternateItem
        var side = other && other[_axis] < page[_axis] ? -1 : 1
        if (other && Math.abs(_position) >= switchThreshold) {
            _waitingItem = null
            currentItem = other
            _alternateItem = page
            side = -side
        }
        _slide(side, Easing.OutQuad)
    }

    onAbsoluteProgressChanged: {
        if (panning)
            _pan()
    }

    Behavior on overshoot { SmoothedAnimation { duration: 200 } }

    ParallelAnimation {
        id: slideAnimation

        NumberAnimation {
            id: currentAnimation
            property: root._axis
            to: 0
            duration: root.flickDuration
        }
        NumberAnimation {
            id: alternateAnimation
            property: root._axis
            duration: root.flickDuration
        }
        onStopped: root._slideEnded()
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        drag {
            target: dragPoint
            axis: root._vertical ? Drag.YAxis : Drag.XAxis
            minimumX: -root.width
            maximumX: root.width
            minimumY: -root.height
            maximumY: root.height
            threshold: KeelSilica.Screen.pixelDensity * 5 // 5 mm
            filterChildren: true
        }
        drag.onActiveChanged: {
            if (drag.active) {
                root.absoluteProgress = Qt.binding(function() { return root._vertical ? dragPoint.y : dragPoint.x })
                root.panning = root.pan
                if (root.panning)
                    root._beginPan()
            } else {
                var wasPanning = root.panning
                root.panning = false
                root.absoluteProgress = 0
                dragPoint.x = 0
                dragPoint.y = 0
                if (wasPanning)
                    root._endPan()
            }
        }

        Item {
            id: pages
            anchors.fill: parent
        }
    }

    // What the drag moves.
    Item { id: dragPoint }
}
