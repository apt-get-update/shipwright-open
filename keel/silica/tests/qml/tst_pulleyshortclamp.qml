// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// As in Silica, PulleyMenuLogic holds a page that fits at its bound while it
// moves and the menu is shut: under a pull-down menu contentY stays at most
// the menu's _maxDragPosition, under a push-up menu at least
// originY, unless the other end has a menu that is enabled and visible
// (a menu that is only there, disabled or hidden, does not count).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Component {
        id: pullDownPage
        SilicaFlickable {
            width: root.width
            height: root.height
            contentHeight: root.height / 2
            property alias menu: pullDown
            property alias other: pushUp
            PullDownMenu { id: pullDown; MenuItem { text: "Item" } }
            PushUpMenu { id: pushUp; MenuItem { text: "Item" } }
        }
    }

    Component {
        id: pushUpPage
        SilicaFlickable {
            width: root.width
            height: root.height
            contentHeight: root.height / 2
            // As a view that may drag past its bounds, so the clamp is what holds it.
            boundsBehavior: Flickable.DragOverBounds
            property alias menu: pushUp
            property alias other: pullDown
            PullDownMenu { id: pullDown; visible: false; MenuItem { text: "Item" } }
            PushUpMenu { id: pushUp; MenuItem { text: "Item" } }
        }
    }

    TestCase {
        name: "PulleyShortClamp"
        when: windowShown

        function drag(f, dy) {
            var x = f.width / 2
            var y = dy < 0 ? 800 : 100
            var extreme = dy < 0 ? -1e9 : 1e9
            mousePress(f, x, y)
            for (var i = 1; i <= 30; ++i) {
                mouseMove(f, x, y + dy * i / 30, 5)
                extreme = dy < 0 ? Math.max(extreme, f.contentY) : Math.min(extreme, f.contentY)
            }
            mouseRelease(f, x, y + dy)
            return extreme
        }

        function test_pull_down_held_with_a_disabled_menu_below() {
            var f = createTemporaryObject(pullDownPage, root)
            f.other.enabled = false
            tryCompare(f, "moving", false)
            f.contentY = f.menu._inactivePosition
            var most = drag(f, -300)
            verify(most <= f.menu._maxDragPosition + 0.5,
                   "held at _maxDragPosition: " + most + " > " + f.menu._maxDragPosition)
        }

        function test_pull_down_free_with_a_usable_menu_below() {
            var f = createTemporaryObject(pullDownPage, root)
            tryCompare(f, "moving", false)
            f.contentY = f.menu._inactivePosition
            var most = drag(f, -300)
            verify(most > f.menu._maxDragPosition + 50, "the push-up menu can open")
        }

        function test_push_up_held_at_origin_with_a_hidden_menu_above() {
            var f = createTemporaryObject(pushUpPage, root)
            tryCompare(f, "moving", false)
            compare(f.contentY, f.originY)
            var least = drag(f, 300)
            verify(least >= f.originY - 0.5, "held at originY: " + least)
        }

        function test_push_up_free_with_a_usable_menu_above() {
            var f = createTemporaryObject(pushUpPage, root)
            f.other.visible = true
            tryCompare(f, "moving", false)
            var least = drag(f, 300)
            verify(least < f.originY - 50, "the pull-down menu can open: " + least)
        }
    }
}
