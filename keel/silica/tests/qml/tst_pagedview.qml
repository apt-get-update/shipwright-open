// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PagedView and Palette (Sailfish.Silica's public types): pages from a
// model with the documented attached properties, moveTo() with and without
// a transition, changing currentIndex, drags to the next and previous page
// (with wrapping and without), the page cache, itemAt() and exposedItems,
// directions and alignment;
// an app's own Palette.
import QtQuick
import QtQml.Models
import QtTest
import Sailfish.Silica

Item {
    id: root
    width: 400
    height: 600

    property var made: []

    Component {
        id: pagedView
        PagedView {
            width: 400
            height: 600
            model: 6
            delegate: Rectangle {
                id: page
                property int pageIndex: index
                readonly property bool current: PagedView.isCurrentItem
                readonly property bool shown: PagedView.exposed
                readonly property Item owner: PagedView.view
                width: PagedView.contentWidth
                height: PagedView.contentHeight / 2
                color: "gray"
                Component.onCompleted: root.made.push(index)
                MouseArea {
                    id: clicker
                    property int clicks
                    anchors.fill: parent
                    onClicked: clicks++
                }
                property alias clicks: clicker.clicks
            }
        }
    }

    // As jolla-camera's switcher: an ObjectModel of two full-size items, the
    // second current, one with its own `visible` binding.
    Component {
        id: objectPagedView
        PagedView {
            id: ov
            width: 400
            height: 600
            wrapMode: PagedView.NoWrap
            currentIndex: 1
            property bool showFirst: true
            // What a currentItem handler sees (the switcher reads it there).
            property bool currentAtChange
            onCurrentItemChanged: currentAtChange = currentItem ? currentItem.current : false
            model: ObjectModel {
                Rectangle {
                    objectName: "first"
                    width: 400; height: 600; color: "red"
                    visible: ov.showFirst
                    readonly property bool current: PagedView.isCurrentItem
                }
                Rectangle {
                    objectName: "second"
                    width: 400; height: 600; color: "blue"
                    readonly property bool current: PagedView.isCurrentItem
                }
            }
        }
    }

    // As jolla-camera: the camera roll (a NoWrap PagedView, newest first,
    // older photos to the left) inside the switcher's first page.
    Component {
        id: nestedPagedView
        PagedView {
            id: outerView
            width: 400
            height: 600
            wrapMode: PagedView.NoWrap
            currentIndex: 0
            property alias roll: rollView
            model: ObjectModel {
                Item {
                    width: 400; height: 600
                    PagedView {
                        id: rollView
                        anchors.fill: parent
                        model: 3
                        direction: PagedView.RightToLeft
                        wrapMode: PagedView.NoWrap
                        delegate: Rectangle { width: 400; height: 600; color: "gray" }
                    }
                }
                Rectangle { width: 400; height: 600; color: "blue" }
            }
        }
    }

    // As Silica's TabView: the contentItem laid out by the view's user.
    Component {
        id: laidOutContent
        PagedView {
            id: lv
            width: 400
            height: 600
            model: 3
            verticalAlignment: PagedView.AlignTop
            contentItem {
                y: 100
                height: lv.height - 100
            }
            delegate: Rectangle {
                width: PagedView.contentWidth
                height: PagedView.contentHeight
                color: "gray"
            }
        }
    }

    // Pages of their own colours, each counting its clicks.
    Component {
        id: colouredPagedView
        PagedView {
            width: 400
            height: 600
            model: 4
            delegate: Rectangle {
                property int pageIndex: index
                readonly property bool shown: PagedView.exposed
                width: PagedView.contentWidth
                height: PagedView.contentHeight
                color: ["#ff0000", "#00ff00", "#0000ff", "#ffff00"][index]
                Component.onCompleted: root.made.push(index)
                MouseArea {
                    id: tapper
                    property int clicks
                    anchors.fill: parent
                    onClicked: clicks++
                }
                property alias clicks: tapper.clicks
            }
        }
    }

    // As the phone probe's view A: TopToBottom declared, the model empty at
    // first and grown later.
    ListModel { id: late }
    Component {
        id: latePagedView
        PagedView {
            width: 400
            height: 300
            direction: PagedView.TopToBottom
            model: late
            delegate: Rectangle {
                property int pageIndex: index
                property int createdDirection: -1
                readonly property bool shown: PagedView.exposed
                width: PagedView.contentWidth
                height: PagedView.contentHeight
                color: "gray"
                Component.onCompleted: {
                    createdDirection = PagedView.direction
                    root.made.push(index)
                }
            }
        }
    }

    ListModel { id: growing }
    ListModel { id: shrinking }
    Component {
        id: growingPagedView
        PagedView {
            width: 400
            height: 600
            model: growing
            direction: PagedView.RightToLeft
            wrapMode: PagedView.NoWrap
            delegate: Rectangle { width: 400; height: 600; color: "gray" }
        }
    }

    Component {
        id: plainPalette
        Item {
            property Palette own: Palette { highlightColor: "#ff0000" }
            SilicaItem { id: silica }
            property alias silica: silica
        }
    }

    // A PagedView in a page that loads in the background, as the camera's
    // roll is: its pages are made in the background too.
    Component {
        id: asyncHost
        Loader {
            asynchronous: true
            sourceComponent: Item {
                property alias view: nested
                width: 400
                height: 600
                PagedView {
                    id: nested
                    anchors.fill: parent
                    model: 5
                    delegate: Rectangle {
                        width: PagedView.contentWidth
                        height: PagedView.contentHeight
                        color: "gray"
                    }
                }
            }
        }
    }

    TestCase {
        name: "PagedView"
        when: windowShown

        function init() { root.made = [] }

        function create(props) {
            var v = createTemporaryObject(pagedView, root, props || {})
            verify(v)
            tryVerify(function() { return v.currentItem !== null })
            return v
        }

        function test_pages_and_attached() {
            var v = create()
            compare(v.count, 6)
            compare(v.currentIndex, 0)
            var page = v.currentItem
            compare(page.pageIndex, 0)
            verify(page.current)
            verify(page.shown)
            compare(page.owner, v)
            compare(page.width, 400)
            compare(page.height, 300)
            // Centred along the other axis.
            compare(page.y, 150)
            compare(page.x, 0)
            // Made ahead: the current page and the next one only.
            compare(root.made.sort(), [0, 1])
            compare(v.contentItem.width, 400)
        }

        // PagedView.direction (Silica's attached type, read/write): the
        // view's direction, followed until the page writes its own.
        function test_attached_direction() {
            var v = create({ "direction": PagedView.RightToLeft })
            var page = v.currentItem
            compare(page.PagedView.direction, PagedView.RightToLeft)
            v.direction = PagedView.TopToBottom
            compare(page.PagedView.direction, PagedView.TopToBottom)
            page.PagedView.direction = PagedView.BottomToTop
            compare(page.PagedView.direction, PagedView.BottomToTop)
            v.direction = PagedView.LeftToRight
            compare(page.PagedView.direction, PagedView.BottomToTop)
        }

        // Writing the attached direction makes it explicit even when it
        // writes the value it has: the view's direction no longer reaches it.
        function test_attached_direction_write_of_the_same_value() {
            var v = create()
            var page = v.currentItem
            var changes = 0
            page.PagedView.directionChanged.connect(function() { ++changes })
            page.PagedView.direction = PagedView.LeftToRight
            compare(changes, 0, "same value: no change signal")
            v.direction = PagedView.RightToLeft
            compare(page.PagedView.direction, PagedView.LeftToRight)
            compare(changes, 0)
        }

        // The view lays out and drags along the current page's attached
        // direction (read at the press), not its own.
        function test_current_page_direction_drives_the_drag() {
            var v = create()
            v.currentItem.PagedView.direction = PagedView.RightToLeft
            // Right to left: a drag to the right pulls the next page in.
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            // Page 1 follows the view's (left to right): back to page 0.
            compare(v.currentItem.PagedView.direction, PagedView.LeftToRight)
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 0)
        }

        function cachedPage(v, index) {
            var children = v.contentItem.children
            for (var i = 0; i < children.length; ++i) {
                if (children[i].pageIndex === index)
                    return children[i]
            }
            return null
        }

        // The view's direction setter only reaches the pages' attached
        // directions: the view reads the current page's at the next accepted
        // press (or current-item change), so the layout keeps its sides
        // until then.
        function test_view_direction_read_at_the_next_press() {
            var v = create({ "moveDuration": 2000 })
            v.moveTo(1)
            var page = v.currentItem
            verify(page.x > 0, "left to right: page 1 comes from the right")
            v.direction = PagedView.RightToLeft
            compare(page.PagedView.direction, PagedView.RightToLeft)
            wait(20)
            verify(page.x > 0, "no re-read in the setter: " + page.x)
            tryCompare(v, "moving", false, 5000)
            // The next press reads right to left: a drag to the right pulls
            // page 2 in from the left.
            var next = cachedPage(v, 2)
            verify(next)
            mousePress(v, 100, 300)
            mouseMove(v, 130, 300, -1, Qt.LeftButton)
            mouseMove(v, 160, 300, -1, Qt.LeftButton)
            mouseMove(v, 180, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            verify(next.x < v.currentItem.x, "page 2 on the left: " + next.x)
            mouseRelease(v, 180, 300)
            tryCompare(v, "moving", false)
        }

        // The direction read at the press drives the whole drag: a write to
        // the current page's attached direction after the press waits for
        // the next press.
        function test_direction_not_read_at_drag_start() {
            var v = create()
            mousePress(v, 100, 300)
            v.currentItem.PagedView.direction = PagedView.RightToLeft
            mouseMove(v, 150, 300, -1, Qt.LeftButton)
            mouseMove(v, 200, 300, -1, Qt.LeftButton)
            mouseMove(v, 300, 300, -1, Qt.LeftButton)
            mouseMove(v, 350, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            mouseRelease(v, 350, 300)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 5, "left to right still: the previous page (wrapped)")
        }

        // A press while a move animation runs takes the view's own
        // direction, not the current page's and not the one read before
        // (1-page-stack.adoc, PagedView, CORRECTED B16 (b)); at rest a press
        // takes the current page's again.
        function test_press_during_a_move_takes_the_view_direction() {
            var v = create({ "moveDuration": 2000 })
            v.moveTo(1)
            verify(v.moving)
            // View: top to bottom (no re-read in the setter); the current
            // page: left to right, its own; read before: left to right.
            v.direction = PagedView.TopToBottom
            v.currentItem.PagedView.direction = PagedView.LeftToRight
            mousePress(v, 200, 420)
            mouseMove(v, 200, 390, -1, Qt.LeftButton)
            mouseMove(v, 200, 360, -1, Qt.LeftButton)
            mouseMove(v, 200, 320, -1, Qt.LeftButton)
            verify(v.dragging, "a vertical drag: the view's direction")
            mouseRelease(v, 200, 320)
            tryCompare(v, "moving", false, 5000)
            // At rest: the current page's own direction, left to right, so a
            // vertical drag does nothing.
            v.currentItem.PagedView.direction = PagedView.LeftToRight
            mousePress(v, 200, 420)
            mouseMove(v, 200, 390, -1, Qt.LeftButton)
            mouseMove(v, 200, 360, -1, Qt.LeftButton)
            mouseMove(v, 200, 320, -1, Qt.LeftButton)
            verify(!v.dragging, "at rest: the page's own direction")
            mouseRelease(v, 200, 320)
        }

        // The child filter reads a press before the child gets it, also when
        // the child takes it (1-page-stack.adoc, PagedView, CORRECTED B16
        // (a)): a direction the child writes in its own press handler waits
        // for the next press.
        function test_child_filter_reads_the_press_first() {
            var v = create()
            var page = v.currentItem
            var area = page.children[0]
            verify(area.hasOwnProperty("clicks"), "the page's MouseArea")
            var write = function() {
                if (area.pressed)
                    page.PagedView.direction = PagedView.RightToLeft
            }
            area.pressedChanged.connect(write)
            mousePress(v, 100, 300)
            verify(area.pressed, "the child has the press")
            compare(page.PagedView.direction, PagedView.RightToLeft)
            mouseMove(v, 130, 300, -1, Qt.LeftButton)
            mouseMove(v, 160, 300, -1, Qt.LeftButton)
            mouseMove(v, 180, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            // Left to right, read before the write: a drag to the right
            // pulls the previous page (5, wrapped) in from the left.
            var pulled = v.itemAt(5)
            verify(pulled !== null, "the previous page is pulled in")
            verify(pulled.x < page.x, "from the left: " + pulled.x)
            compare(v.itemAt(1), null)
            mouseRelease(v, 180, 300)
            area.pressedChanged.disconnect(write)
            tryCompare(v, "moving", false)
        }

        // The same with a finger (1-page-stack.adoc, PagedView, ANSWERED B18:
        // a touch press is read like a mouse press, before the child).
        function test_child_filter_reads_a_finger_press_first() {
            var v = create()
            var page = v.currentItem
            var area = page.children[0]
            verify(area.hasOwnProperty("clicks"), "the page's MouseArea")
            var write = function() {
                if (area.pressed)
                    page.PagedView.direction = PagedView.RightToLeft
            }
            area.pressedChanged.connect(write)
            var finger = touchEvent(v)
            finger.press(0, v, 100, 300).commit()
            verify(area.pressed, "the child has the press")
            compare(page.PagedView.direction, PagedView.RightToLeft)
            var x = 100
            for (var i = 0; i < 8; ++i) {
                x += 15
                finger.move(0, v, x, 300).commit()
                wait(10)
            }
            verify(v.dragging, "a finger drag")
            var pulled = v.itemAt(5)
            verify(pulled !== null, "the previous page is pulled in")
            verify(pulled.x < page.x, "from the left: " + pulled.x)
            compare(v.itemAt(1), null)
            finger.release(0, v, x, 300).commit()
            area.pressedChanged.disconnect(write)
            tryCompare(v, "moving", false)
        }

        // The contentItem is a focus scope that has the focus
        // (1-page-stack.adoc, PagedView "Defaults").
        function test_content_item_is_a_focus_scope_with_focus() {
            var v = create()
            verify(v.contentItem.focus, "contentItem has the focus in the view")
            v.forceActiveFocus()
            tryVerify(function() { return v.activeFocus })
            verify(v.contentItem.activeFocus, "a focus scope in the focus chain")
        }

        // The left button only (1-page-stack.adoc, PagedView "Defaults"): a
        // right-button drag moves nothing. (The view has no mouse handlers of
        // its own, so its accepted buttons show nowhere else on the host.)
        function test_left_button_only() {
            var v = create()
            mousePress(v, 300, 300, Qt.RightButton)
            mouseMove(v, 250, 300, -1, Qt.RightButton)
            mouseMove(v, 200, 300, -1, Qt.RightButton)
            mouseMove(v, 150, 300, -1, Qt.RightButton)
            verify(!v.dragging)
            mouseRelease(v, 150, 300, Qt.RightButton)
            compare(v.currentIndex, 0)
            compare(v.currentItem.x, 0)
        }

        function test_current_page_direction_drives_the_axis() {
            var v = create({ "verticalAlignment": PagedView.AlignTop })
            v.currentItem.PagedView.direction = PagedView.TopToBottom
            // A horizontal drag does nothing now; a vertical one moves.
            mouseDrag(v, 300, 300, -250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 0)
            mousePress(v, 200, 500)
            mouseMove(v, 200, 450, -1, Qt.LeftButton)
            mouseMove(v, 200, 400, -1, Qt.LeftButton)
            mouseMove(v, 200, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            var next = v.itemAt(1)
            verify(next !== null, "page 1 is pulled in")
            compare(next.x, 0)
            verify(next.y > v.currentItem.y, "below: " + next.y)
            mouseRelease(v, 200, 300)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            compare(v.currentItem.y, 0)
        }

        // Native defaults (1-page-stack.adoc "Defaults"): the thresholds are
        // Qt's start drag distance and Screen.width / 6 (an int).
        function test_native_defaults() {
            var v = create()
            compare(v.direction, PagedView.LeftToRight)
            compare(v.horizontalAlignment, PagedView.AlignHCenter)
            compare(v.verticalAlignment, PagedView.AlignVCenter)
            compare(v.wrapMode, PagedView.Wrap)
            compare(v.cacheSize, 5)
            compare(v.moveDuration, 300)
            compare(v.horizontalSpacing, 0)
            compare(v.verticalSpacing, 0)
            verify(v.interactive)
            compare(v.dragThreshold, Qt.styleHints.startDragDistance)
            compare(v.moveDragThreshold, Math.floor(Screen.width / 6))
        }

        // Silica's itemAt() and exposedItems, which its TabButton reads.
        function test_item_at_and_exposed_items() {
            var v = create()
            compare(v.itemAt(0), v.currentItem)
            compare(v.itemAt(3), null, "outside the cache")
            compare(v.exposedItems.length, 1)
            compare(v.exposedItems[0], v.currentItem)
            v.moveTo(2, PagedView.Immediate)
            compare(v.itemAt(2), v.currentItem)
            compare(v.exposedItems[0].pageIndex, 2)
        }

        // itemAt() gives only the current and the alternate page (the one
        // slid to or from), not the other cached ones.
        function test_item_at_current_and_alternate_only() {
            var v = create()
            verify(root.made.indexOf(1) >= 0, "page 1 is made (cached)")
            compare(v.itemAt(1), null, "cached, but neither current nor alternate")
            compare(v.itemAt(5), null)
            // A drag pulling page 1 in makes it the alternate.
            mousePress(v, 300, 300)
            mouseMove(v, 250, 300, -1, Qt.LeftButton)
            mouseMove(v, 200, 300, -1, Qt.LeftButton)
            mouseMove(v, 150, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            compare(v.itemAt(1).pageIndex, 1)
            mouseRelease(v, 150, 300)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            // At rest there is no alternate: the page slid from, kept, is
            // not given (phone-values.adoc, probe pagedview), nor page 2.
            compare(v.itemAt(1), v.currentItem)
            compare(v.itemAt(0), null, "slid from, at rest")
            compare(v.itemAt(2), null)
            // During an animated move the page slid from is the alternate,
            // until the move ends.
            v.moveTo(3)
            compare(v.itemAt(1).pageIndex, 1, "slid from")
            compare(v.itemAt(0), null)
            tryCompare(v, "moving", false)
            compare(v.itemAt(3), v.currentItem)
            compare(v.itemAt(1), null, "slid from, after the move")
            // A drag that springs back leaves no alternate either.
            mousePress(v, 300, 300)
            mouseMove(v, 280, 300, 100, Qt.LeftButton)
            mouseMove(v, 260, 300, 100, Qt.LeftButton)
            mouseMove(v, 240, 300, 100, Qt.LeftButton)
            verify(v.dragging)
            compare(v.itemAt(4).pageIndex, 4, "pulled in")
            mouseRelease(v, 240, 300)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 3)
            compare(v.itemAt(4), null, "sprung back")
        }

        function test_move_to() {
            var v = create()
            v.moveTo(3, PagedView.Immediate)
            compare(v.currentIndex, 3)
            compare(v.currentItem.pageIndex, 3)
            compare(v.currentItem.x, 0)
            verify(!v.moving)
            v.moveTo(4, PagedView.Animated)
            compare(v.currentIndex, 4)
            verify(v.moving)
            tryCompare(v, "moving", false)
            compare(v.currentItem.x, 0)
            verify(v.currentItem.current)
            // Writing currentIndex animates too.
            v.currentIndex = 2
            verify(v.moving)
            tryCompare(v, "moving", false)
            compare(v.currentItem.pageIndex, 2)
            v.moveTo(99, PagedView.Immediate)
            compare(v.currentIndex, 2)
        }

        function test_drag_to_next_and_previous() {
            var v = create()
            mouseDrag(v, 300, 300, -250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 0)
            // Wrap (the default): before the first is the last.
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 5)
            // A short drag springs back.
            mouseDrag(v, 200, 300, -30, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 5)
            compare(v.currentItem.x, 0)
            // A tap still reaches the page.
            mouseClick(v, 200, 300)
            compare(v.currentItem.clicks, 1)
        }

        function test_no_wrap() {
            var v = create({ "wrapMode": PagedView.NoWrap })
            compare(root.made.sort(), [0, 1])
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 0)
            v.moveTo(5, PagedView.Immediate)
            mouseDrag(v, 300, 300, -250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 5)
        }

        function test_right_to_left_and_vertical() {
            var v = create({ "direction": PagedView.RightToLeft })
            // The next page comes from the left.
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            var w = create({ "direction": PagedView.TopToBottom, "verticalAlignment": PagedView.AlignTop })
            compare(w.currentItem.y, 0)
            mouseDrag(w, 200, 500, 0, -300)
            tryCompare(w, "moving", false)
            compare(w.currentIndex, 1)
            verify(w.interactive)
            w.interactive = false
            mouseDrag(w, 200, 500, 0, -300)
            wait(50)
            compare(w.currentIndex, 1)
        }

        function test_nested_drag_hands_on_at_the_end() {
            var v = createTemporaryObject(nestedPagedView, root)
            verify(v)
            tryVerify(function() { return v.currentItem !== null && v.roll.currentItem !== null })
            // Older photos: the roll moves, the switcher stays.
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v.roll, "moving", false)
            compare(v.roll.currentIndex, 1)
            compare(v.currentIndex, 0)
            // Back to the newest, then past it: the switcher moves on.
            mouseDrag(v, 300, 300, -250, 0)
            tryCompare(v.roll, "moving", false)
            compare(v.roll.currentIndex, 0)
            var sawMoving = false
            v.movingChanged.connect(function() { if (v.moving) sawMoving = true })
            mouseDrag(v, 300, 300, -250, 0)
            tryCompare(v, "moving", false)
            verify(sawMoving)
            compare(v.currentIndex, 1)
            compare(v.roll.currentIndex, 0)
        }

        function test_nested_drag_without_a_page_for_either() {
            var v = createTemporaryObject(nestedPagedView, root)
            tryVerify(function() { return v.currentItem !== null && v.roll.currentItem !== null })
            v.roll.moveTo(2, PagedView.Immediate)
            // The oldest photo, dragged further: neither has a page there.
            mouseDrag(v, 100, 300, 250, 0)
            tryCompare(v.roll, "moving", false)
            tryCompare(v, "moving", false)
            compare(v.roll.currentIndex, 2)
            compare(v.currentIndex, 0)
        }

        function test_cache_size() {
            var v = create({ "cacheSize": 0, "wrapMode": PagedView.NoWrap })
            compare(root.made, [0])
            v.moveTo(2, PagedView.Immediate)
            compare(root.made, [0, 2])
        }

        function test_palette() {
            var item = createTemporaryObject(plainPalette, root)
            compare(String(item.own.highlightColor), "#ff0000")
            verify(item.own.secondaryHighlightColor !== Theme.secondaryHighlightColor)
            compare(String(item.silica.palette.primaryColor), String(Theme.primaryColor))
            item.silica.palette.highlightColor = "#00ff00"
            compare(String(item.silica.palette.highlightColor), "#00ff00")
        }

        function test_objectModel() {
            var v = createTemporaryObject(objectPagedView, root)
            verify(v)
            compare(v.count, 2)
            var first = v.model.get(0), second = v.model.get(1)
            tryCompare(v, "currentItem", second)
            verify(second.current)
            verify(v.currentAtChange)
            verify(!first.current)
            // The current item is in view, the other beside it.
            compare(second.mapToItem(v, 0, 0).x, 0)
            compare(first.mapToItem(v, 0, 0).x, -400)
            // The app's own visible binding is kept.
            v.showFirst = false
            verify(!first.visible)
            v.showFirst = true
            verify(first.visible)
            v.moveTo(0, PagedView.Immediate)
            compare(v.currentItem, first)
            verify(first.current)
            verify(v.currentAtChange)
            compare(first.mapToItem(v, 0, 0).x, 0)
            compare(second.mapToItem(v, 0, 0).x, 400)
        }

        // A model that grows while shown (the camera roll): no binding loop
        // on count, and the pages follow.
        // Deleting the page on show, as the camera's roll does: the view
        // releases its pages after the model is done, so Qt 6 does not crash
        // in DelegateModel, and the next page shows.
        function test_removing_the_current_page() {
            shrinking.clear()
            for (var i = 0; i < 4; ++i)
                shrinking.append({ n: i })
            var v = createTemporaryObject(growingPagedView, root, { model: shrinking })
            compare(v.count, 4)
            shrinking.remove(v.currentIndex)
            wait(50)
            compare(v.count, 3)
            verify(v.currentItem !== null)
            shrinking.remove(v.currentIndex)
            shrinking.remove(v.currentIndex)
            wait(50)
            compare(v.count, 1)
            verify(v.currentItem !== null)
            verify(v.currentItem.visible)
        }

        function test_pagesMadeInTheBackground() {
            var host = createTemporaryObject(asyncHost, root)
            tryCompare(host, "status", Loader.Ready)
            var v = host.item.view
            compare(v.count, 5)
            tryVerify(function() { return v.currentItem !== null })
            verify(v.currentItem.visible)
        }

        function test_growingModel() {
            failOnWarning(/Binding loop/)
            growing.clear()
            var v = createTemporaryObject(growingPagedView, root)
            compare(v.count, 0)
            growing.append({ n: 1 })
            growing.append({ n: 2 })
            growing.insert(0, { n: 0 })
            compare(v.count, 3)
            verify(v.currentItem !== null)
        }

        // The native type's API (Keel's Silica spec, 0-api-reference.adoc
        // and 1-page-stack.adoc "PagedView"): enum values, the int
        // thresholds, distanceChanged, Control's palette and highlighted.
        function test_native_api() {
            var v = create()
            compare(PagedView.LeftToRight, 0)
            compare(PagedView.BottomToTop, 3)
            compare(PagedView.AlignLeft, 1)
            compare(PagedView.AlignHCenter, 4)
            compare(PagedView.AlignRight, 2)
            compare(PagedView.AlignTop, 32)
            compare(PagedView.AlignVCenter, 128)
            compare(PagedView.AlignBottom, 64)
            compare(PagedView.NoWrap, 0)
            compare(PagedView.WrapBegin, 1)
            compare(PagedView.WrapEnd, 2)
            compare(PagedView.Wrap, 3)
            compare(PagedView.Animated, 0)
            compare(PagedView.Immediate, 1)
            verify(typeof v.distanceChanged === "function", "distanceChanged")
            verify(typeof v.exposedItemsChanged === "function", "exposedItemsChanged")
            v.moveDragThreshold = 10.7
            compare(v.moveDragThreshold, 10, "moveDragThreshold is an int")
            verify(v.palette !== undefined && v.palette !== null)
            compare(v.highlighted, false)
            compare(v.contentItem.parent, v)
            var distance = 0
            v.distanceChanged.connect(function() { ++distance })
            v.moveTo(1)
            tryCompare(v, "moving", false)
            verify(distance > 0, "distanceChanged while the pages move")
        }

        // moveTo(): an index out of range does nothing, with either
        // transition; moveTo(index) animates.
        function test_move_to_bounds() {
            var v = create()
            v.moveTo(-1)
            v.moveTo(-1, PagedView.Immediate)
            v.moveTo(6)
            v.moveTo(6, PagedView.Immediate)
            compare(v.currentIndex, 0)
            verify(!v.moving)
            v.moveTo(5, PagedView.Immediate)
            compare(v.currentIndex, 5)
            verify(!v.moving)
            v.moveTo(4)
            compare(v.currentIndex, 4)
            verify(v.moving, "moveTo(index) is Animated")
            tryCompare(v, "moving", false)
        }

        // moveTo() moves the way of the sign of (target - current), even
        // where wrapping the other way would be shorter.
        function test_move_to_sign() {
            var v = create({ "moveDuration": 2000 })
            v.moveTo(5)
            verify(v.moving)
            verify(v.currentItem.x > 0, "page 5 comes from the right: " + v.currentItem.x)
            v.moveTo(0, PagedView.Immediate)
            v.moveTo(5, PagedView.Immediate)
            v.moveTo(0)
            verify(v.currentItem.x < 0, "page 0 comes from the left: " + v.currentItem.x)
            var r = create({ "moveDuration": 2000, "direction": PagedView.RightToLeft })
            r.moveTo(2)
            verify(r.currentItem.x < 0, "right to left: a greater index comes from the left")
        }

        // wrapMode: WrapBegin wraps before the first page only, WrapEnd
        // after the last only; wrapping needs more than one page.
        function test_wrap_modes() {
            var b = create({ "wrapMode": PagedView.WrapBegin })
            mouseDrag(b, 100, 300, 250, 0)
            tryCompare(b, "moving", false)
            compare(b.currentIndex, 5, "WrapBegin: before the first is the last")
            mouseDrag(b, 300, 300, -250, 0)
            tryCompare(b, "moving", false)
            compare(b.currentIndex, 5, "WrapBegin: nothing after the last")
            var e = create({ "wrapMode": PagedView.WrapEnd })
            mouseDrag(e, 100, 300, 250, 0)
            tryCompare(e, "moving", false)
            compare(e.currentIndex, 0, "WrapEnd: nothing before the first")
            e.moveTo(5, PagedView.Immediate)
            mouseDrag(e, 300, 300, -250, 0)
            tryCompare(e, "moving", false)
            compare(e.currentIndex, 0, "WrapEnd: after the last is the first")
            var one = create({ "model": 1 })
            root.made = []
            mouseDrag(one, 100, 300, 250, 0)
            tryCompare(one, "moving", false)
            compare(one.currentIndex, 0)
            compare(one.currentItem.x, 0)
            compare(root.made, [], "one page: no wrapped copy")
        }

        // The attached object's signals (spec names) and an item that is
        // not a page finding its view among its ancestors.
        function test_attached_signals_and_ancestor() {
            var v = create()
            var page = v.currentItem
            var widths = 0, currents = 0
            page.PagedView.contentWidthChanged.connect(function() { ++widths })
            page.PagedView.currentItemChanged.connect(function() { ++currents })
            v.width = 300
            compare(page.PagedView.contentWidth, 300)
            verify(widths > 0, "contentWidthChanged")
            v.moveTo(1, PagedView.Immediate)
            verify(!page.current)
            verify(currents > 0, "currentItemChanged")
            var child = Qt.createQmlObject("import QtQuick; Item { }", v.currentItem)
            compare(child.PagedView.view, v)
            compare(child.PagedView.contentHeight, 600)
            compare(child.PagedView.direction, PagedView.LeftToRight)
            child.destroy()
        }

        // contentItem follows the view's size until its user lays it out.
        function test_content_item_laid_out_by_the_user() {
            var v = createTemporaryObject(laidOutContent, root)
            tryVerify(function() { return v.currentItem !== null })
            compare(v.contentItem.y, 100)
            compare(v.contentItem.height, 500)
            compare(v.currentItem.height, 500)
            v.height = 500
            compare(v.contentItem.height, 400, "the user's binding stays")
            compare(v.currentItem.height, 400)
            v.width = 300
            compare(v.contentItem.width, 300, "the width still follows the view")
            compare(v.currentItem.width, 300)
        }

        // Made ahead (phone-values.adoc, probe pagedview): the current page
        // and the next one; a move makes the new next one, a drag the page it
        // pulls in; made pages stay.
        function test_made_ahead_current_and_next() {
            var v = create()
            compare(root.made.sort(), [0, 1])
            v.moveTo(1, PagedView.Immediate)
            compare(root.made.sort(), [0, 1, 2])
            compare(cachedPage(v, 0).pageIndex, 0, "page 0 is kept")
            v.moveTo(0, PagedView.Immediate)
            compare(root.made.sort(), [0, 1, 2])
            // Wrap: a drag to the right pulls the last page in, made now.
            mousePress(v, 100, 300)
            mouseMove(v, 130, 300, -1, Qt.LeftButton)
            mouseMove(v, 160, 300, -1, Qt.LeftButton)
            mouseMove(v, 180, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            compare(root.made.sort(), [0, 1, 2, 5])
            compare(v.itemAt(5).pageIndex, 5)
            mouseRelease(v, 180, 300)
            tryCompare(v, "moving", false)
        }

        // A made page out of sight rests where the current page does,
        // visible but not exposed (phone-values.adoc, probe pagedview), and
        // is not drawn nor takes the current page's taps.
        function test_pages_out_of_sight_rest_under_the_current() {
            var v = createTemporaryObject(colouredPagedView, root)
            tryVerify(function() { return v.currentItem !== null })
            var next = cachedPage(v, 1)
            verify(next)
            var at = next.mapToItem(v, 0, 0)
            compare(Qt.point(at.x, at.y), Qt.point(0, 0))
            verify(next.visible)
            verify(!next.shown)
            compare(v.exposedItems.length, 1)
            var image = grabImage(v)
            compare(String(image.pixel(200, 300)), "#ff0000", "the current page is drawn")
            mouseClick(v, 200, 300)
            compare(v.currentItem.clicks, 1)
            compare(next.clicks, 0, "the page under it takes no tap")
            // A drag lays the next page out beside the current one.
            mousePress(v, 300, 300)
            mouseMove(v, 250, 300, -1, Qt.LeftButton)
            mouseMove(v, 200, 300, -1, Qt.LeftButton)
            mouseMove(v, 150, 300, -1, Qt.LeftButton)
            verify(v.dragging)
            verify(next.shown)
            verify(next.x > v.currentItem.x, "beside: " + next.x)
            mouseRelease(v, 150, 300)
            tryCompare(v, "moving", false)
            compare(v.currentIndex, 1)
            // Page 0 is now the one out of sight: back under the current page.
            var first = cachedPage(v, 0)
            at = first.mapToItem(v, 0, 0)
            compare(Qt.point(at.x, at.y), Qt.point(0, 0))
            verify(first.visible)
            verify(!first.shown)
            image = grabImage(v)
            compare(String(image.pixel(200, 300)), "#00ff00", "page 1 is drawn, not page 0 or 2")
            mouseClick(v, 200, 300)
            compare(v.currentItem.clicks, 1)
            compare(first.clicks, 1, "page 0: only its first tap")
            compare(cachedPage(v, 2).clicks, 0)
        }

        // The phone probe's view A: pages made after a TopToBottom write
        // report TopToBottom; the current page and the next one are made;
        // the next one rests at 0,0, visible, not exposed.
        function test_late_pages_of_a_vertical_view() {
            late.clear()
            var v = createTemporaryObject(latePagedView, root)
            compare(v.count, 0)
            for (var i = 0; i < 3; ++i)
                late.append({ n: i })
            tryVerify(function() { return v.currentItem !== null })
            compare(root.made.sort(), [0, 1])
            var next = cachedPage(v, 1)
            compare(next.createdDirection, PagedView.TopToBottom)
            compare(next.PagedView.direction, PagedView.TopToBottom)
            compare(v.currentItem.createdDirection, PagedView.TopToBottom)
            var at = next.mapToItem(v, 0, 0)
            compare(Qt.point(at.x, at.y), Qt.point(0, 0))
            verify(next.visible)
            verify(!next.shown)
            compare(v.itemAt(1), null)
            v.moveTo(1, PagedView.Immediate)
            compare(root.made.sort(), [0, 1, 2])
            compare(cachedPage(v, 2).createdDirection, PagedView.TopToBottom)
            at = cachedPage(v, 0).mapToItem(v, 0, 0)
            compare(Qt.point(at.x, at.y), Qt.point(0, 0))
        }

        // exposedItems: the pages shown even in part, as they move.
        function test_exposed_items_follow_a_drag() {
            var v = create()
            var changes = 0
            v.exposedItemsChanged.connect(function() { ++changes })
            mousePress(v, 300, 300)
            mouseMove(v, 250, 300, -1, Qt.LeftButton)
            mouseMove(v, 200, 300, -1, Qt.LeftButton)
            mouseMove(v, 150, 300, -1, Qt.LeftButton)
            compare(v.exposedItems.length, 2)
            verify(changes > 0)
            mouseRelease(v, 150, 300)
            tryCompare(v, "moving", false)
            compare(v.exposedItems.length, 1)
            compare(v.exposedItems[0], v.currentItem)
        }
    }
}
