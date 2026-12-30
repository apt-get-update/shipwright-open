// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// VerticalAutoScroll and HorizontalAutoScroll: when they work, which flickable
// they scroll, where to, and what stops them.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    // A view 320 high on an item at 600, 100 high.
    Component {
        id: viewComponent
        Flickable {
            property alias item: item
            property int resized
            width: 540
            height: 320
            contentHeight: 3000
            onHeightChanged: resized++

            Item {
                id: item
                y: 600
                width: 100
                height: 100
                VerticalAutoScroll.animated: false
            }
        }
    }

    // The item in a flickable of its own, in the page's.
    Component {
        id: nestedComponent
        Flickable {
            id: outer
            property alias item: item
            property alias inner: inner
            width: 540
            height: 320
            contentHeight: 3000

            Flickable {
                id: inner
                y: 600
                width: 540
                height: 100
                contentWidth: 2000
                contentHeight: 100

                Item {
                    id: item
                    width: 100
                    height: 100
                    VerticalAutoScroll.animated: false
                }
            }
        }
    }

    Component {
        id: hiddenComponent
        Flickable {
            property alias item: item
            property alias inner: inner
            width: 540
            height: 320
            contentHeight: 3000

            Flickable {
                id: inner
                property int __silica_hidden_flickable
                y: 600
                width: 540
                height: 100
                contentHeight: 100

                Item {
                    id: item
                    width: 100
                    height: 100
                    VerticalAutoScroll.animated: false
                }
            }
        }
    }

    // An item around the one that has the cursor.
    Component {
        id: aroundComponent
        Flickable {
            property alias around: around
            property alias inside: inside
            width: 540
            height: 320
            contentHeight: 3000

            Item {
                id: around
                y: 600
                width: 540
                height: 200
                VerticalAutoScroll.animated: false

                Item {
                    id: inside
                    width: 540
                    height: 100
                    VerticalAutoScroll.animated: false
                }
            }
        }
    }

    Component {
        id: wideComponent
        Flickable {
            property alias item: item
            width: 320
            height: 100
            contentWidth: 3000
            flickableDirection: Flickable.HorizontalFlick

            Item {
                id: item
                x: 600
                width: 100
                height: 100
                HorizontalAutoScroll.animated: false
                HorizontalAutoScroll.rightMargin: 10
            }
        }
    }

    Component {
        id: boundComponent
        Flickable {
            property alias item: item
            property bool allowed: true
            width: 540
            height: 320
            contentHeight: 3000
            interactive: allowed

            Item {
                id: item
                y: 100
                width: 100
                height: 100
                VerticalAutoScroll.modal: true
            }
        }
    }

    SignalSpy { id: moves; signalName: "contentYChanged" }

    TestCase {
        name: "AutoScroll"
        when: windowShown

        function init() { failOnWarning(/.?/) }
        function cleanup() { moves.target = null }

        function make(component) {
            var o = createTemporaryObject(component, root)
            verify(o)
            verify(o.item !== null)
            return o
        }

        // Everything asked for has happened, without waiting for an animation.
        function turn() { wait(1); wait(1) }

        function test_defaults() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            compare(a.keepVisible, false)
            compare(a.hasCursor, false)
            compare(a.cursorRectangle, Qt.rect(0, 0, 0, 0))
            compare(a.modal, false)
            compare(a.restorePosition, false)
            compare(o.item.HorizontalAutoScroll.animated, true)
        }

        // An item that only sets a margin is left alone.
        function test_attaching_alone_does_nothing() {
            var o = make(viewComponent)
            o.item.VerticalAutoScroll.bottomMargin = 10
            o.item.height = 150
            wait(300)
            compare(o.contentY, 0)
        }

        function test_has_cursor() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.cursorRectangle = Qt.rect(0, 10, 2, 20)
            compare(a.hasCursor, true)
            compare(a.cursorRectangle, Qt.rect(0, 10, 2, 20))
            a.cursorRectangle = undefined
            compare(a.hasCursor, false)
            compare(a.cursorRectangle, Qt.rect(0, 0, 0, 0))
        }

        // The cursor alone: only its line comes in, by the nearest edge, at once.
        function test_cursor_at_once() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.cursorRectangle = Qt.rect(0, 0, 2, 20)
            turn()
            compare(o.contentY, 620 - 320)
            a.animated = true // of no account for the cursor
            a.cursorRectangle = Qt.rect(0, 40, 2, 20)
            turn()
            compare(o.contentY, 660 - 320)
            o.contentY = 1000
            a.cursorRectangle = Qt.rect(0, 50, 2, 20)
            turn()
            compare(o.contentY, 650)
        }

        // With both, the whole item.
        function test_item_and_cursor() {
            var o = make(viewComponent)
            o.contentY = 330 // half of the item is in view
            var a = o.item.VerticalAutoScroll
            a.cursorRectangle = Qt.rect(0, 0, 2, 20)
            a.keepVisible = true
            turn()
            compare(o.contentY, 700 - 320)
        }

        function test_joining_animated() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.animated = true
            moves.target = o
            moves.clear()
            a.keepVisible = true
            tryCompare(o, "contentY", 700 - 320)
            verify(moves.count > 1, "in steps: " + moves.count)
        }

        function test_scroll_and_fixup() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.keepVisible = true
            turn()
            compare(o.contentY, 380)
            o.contentY = 0 // by the app: nothing follows
            wait(100)
            compare(o.contentY, 0)
            a.fixup()
            turn()
            compare(o.contentY, 380)
            o.contentY = 0
            a.animated = true
            a.fixup()
            turn()
            compare(o.contentY, 380)
            o.contentY = 0
            moves.target = o
            moves.clear()
            a.scroll()
            tryCompare(o, "contentY", 380)
            verify(moves.count > 1, "in steps: " + moves.count)
        }

        function test_margin_and_move_do_not_scroll() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.keepVisible = true
            turn()
            compare(o.contentY, 380)
            a.bottomMargin = 30
            o.item.y = 650
            wait(100)
            compare(o.contentY, 380)
            a.fixup()
            turn()
            compare(o.contentY, 750 + 30 - 320)
        }

        // Larger than the view: the nearest edge.
        function test_larger_than_view_data() {
            return [
                { tag: "from above", from: 0, to: 600 },
                { tag: "from below", from: 2600, to: 1600 - 320 },
                { tag: "covered", from: 800, to: 800 }
            ]
        }
        function test_larger_than_view(row) {
            var o = make(viewComponent)
            o.item.height = 1000
            o.contentY = row.from
            o.item.VerticalAutoScroll.keepVisible = true
            turn()
            compare(o.contentY, row.to)
        }

        function test_horizontal() {
            var o = make(wideComponent)
            o.item.HorizontalAutoScroll.keepVisible = true
            turn()
            compare(o.contentX, 700 + 10 - 320)
        }

        // A flickable that only moves the other way is passed over.
        function test_other_axis_passed_over() {
            var o = make(nestedComponent)
            o.inner.flickableDirection = Flickable.HorizontalFlick
            o.item.VerticalAutoScroll.keepVisible = true
            turn()
            compare(o.contentY, 380)
            compare(o.inner.contentY, 0)
        }

        function test_hidden_flickable_passed_over() {
            var o = make(hiddenComponent)
            o.item.VerticalAutoScroll.keepVisible = true
            turn()
            compare(o.contentY, 380)
            compare(o.inner.contentY, 0)
        }

        // The outer one has the last word.
        function test_one_around_another_data() {
            return [ { tag: "inner first", inner: true }, { tag: "outer first", inner: false } ]
        }
        function test_one_around_another(row) {
            var o = createTemporaryObject(aroundComponent, root)
            verify(o)
            if (row.inner)
                o.inside.VerticalAutoScroll.cursorRectangle = Qt.rect(0, 0, 2, 20)
            o.around.VerticalAutoScroll.keepVisible = true
            if (!row.inner)
                o.inside.VerticalAutoScroll.cursorRectangle = Qt.rect(0, 0, 2, 20)
            turn()
            compare(o.contentY, 800 - 320)
        }

        // The view goes back as the item gives the room back, no further than
        // where it was.
        function test_restore_position() {
            var o = make(viewComponent)
            o.contentY = 350
            o.item.height = 40
            var a = o.item.VerticalAutoScroll
            a.restorePosition = true
            a.keepVisible = true
            turn()
            compare(o.contentY, 350)
            o.item.height = 200
            turn()
            compare(o.contentY, 480)
            o.item.height = 100
            turn()
            compare(o.contentY, 380)
            o.item.height = 0
            turn()
            compare(o.contentY, 350)
        }

        function test_stays_without_restore_position() {
            var o = make(viewComponent)
            o.contentY = 350
            var a = o.item.VerticalAutoScroll
            a.keepVisible = true
            turn()
            compare(o.contentY, 380)
            o.item.height = 10
            turn()
            compare(o.contentY, 380)
        }

        // The finger wins: neither the item nor the cursor is followed, until
        // the cursor changes.
        function test_drag_by_hand() {
            var o = make(viewComponent)
            var a = o.item.VerticalAutoScroll
            a.keepVisible = true
            a.cursorRectangle = Qt.rect(0, 0, 2, 20)
            turn()
            compare(o.contentY, 380)
            mousePress(o, 300, 40)
            for (var y = 40; y <= 300; y += 20)
                mouseMove(o, 300, y, 20)
            wait(150) // no flick
            mouseRelease(o, 300, 300)
            tryCompare(o, "moving", false)
            var dragged = o.contentY
            verify(dragged < 280, "dragged away: " + dragged)
            o.item.height = 120
            o.height = 310
            wait(200)
            compare(o.contentY, dragged)
            a.cursorRectangle = Qt.rect(0, 10, 2, 20)
            turn()
            compare(o.contentY, 630 - 310)
        }

        function test_modal() {
            var o = make(boundComponent)
            compare(o.interactive, true)
            o.item.VerticalAutoScroll.keepVisible = true
            compare(o.interactive, false)
            o.item.VerticalAutoScroll.keepVisible = false
            compare(o.interactive, true)
            o.allowed = false // the app's binding is back
            compare(o.interactive, false)
        }

        function test_view_goes_while_modal() {
            var o = boundComponent.createObject(root)
            verify(o)
            o.item.VerticalAutoScroll.keepVisible = true
            compare(o.interactive, false)
            o.destroy()
            wait(50)
        }

        // A view that gets smaller in steps: one scroll, after the last.
        function test_view_shrinks_in_steps() {
            var o = make(viewComponent)
            o.item.VerticalAutoScroll.keepVisible = true
            turn()
            compare(o.contentY, 380)
            moves.target = o
            moves.clear()
            o.resized = 0
            for (var i = 0; i < 12; ++i) {
                o.height -= 10
                turn()
                compare(o.contentY, 700 - o.height) // with it at each step
            }
            compare(o.resized, 12) // the app's own handler still runs
            compare(moves.count, 12)
            compare(o.contentY, 700 - 200)
            // Larger again: in view, nothing to do.
            o.height = 320
            wait(150)
            compare(o.contentY, 500)
        }
    }

    TestCase {
        name: "AutoScrollAttachee"

        function test_not_an_item() {
            ignoreWarning(/Attachee is not a QQuickItem/)
            var o = createTemporaryQmlObject("import QtQuick 2.6; QtObject { }", root)
            verify(o)
            verify(o.VerticalAutoScroll.keepVisible === undefined)
        }
    }
}
