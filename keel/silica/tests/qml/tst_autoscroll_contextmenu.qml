// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A context menu near the lower edge: the list moves up as the menu unrolls,
// and goes back with it as it closes.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    SilicaListView {
        id: list
        width: parent.width
        height: 500
        model: 40
        delegate: ListItem {
            id: row
            objectName: "row" + index
            contentHeight: 100
            menu: Component {
                ContextMenu {
                    MenuItem { text: "One" }
                    MenuItem { text: "Two" }
                    MenuItem { text: "Three" }
                }
            }
        }
    }

    // A menu in a strip that moves sideways: the page is the one to scroll.
    SilicaFlickable {
        id: page
        width: parent.width
        height: 500
        contentHeight: 2000
        visible: false

        SilicaListView {
            id: strip
            y: 380
            width: parent.width
            height: 100
            orientation: ListView.Horizontal
            model: 10
            delegate: ListItem {
                objectName: "cell" + index
                width: 100
                contentHeight: 100
                menu: Component {
                    ContextMenu {
                        MenuItem { text: "One" }
                        MenuItem { text: "Two" }
                    }
                }
            }
        }
    }

    TestCase {
        name: "AutoScrollContextMenu"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            list.contentY = 400
            page.contentY = 0
            wait(50)
        }

        function open(item) {
            verify(item)
            var menu = item.openMenu()
            verify(menu)
            tryVerify(function() { return menu._expanded && !menu._displayHeightAnimating })
            wait(50)
            return menu
        }
        function close(menu) {
            var closed = false
            menu.closed.connect(function() { closed = true })
            menu.close()
            tryVerify(function() { return closed })
            wait(50)
        }

        function test_list_goes_back() {
            var row = findChild(list, "row8") // 800-900, the last one in view
            var menu = open(row)
            var unrolled = menu.height
            verify(unrolled > 0)
            compare(list.contentY, 400 + unrolled)
            close(menu)
            compare(list.contentY, 400)
        }

        // Nothing to make room for: the list never moves.
        function test_list_stays() {
            var menu = open(findChild(list, "row4"))
            compare(list.contentY, 400)
            close(menu)
            compare(list.contentY, 400)
        }

        function test_list_is_not_dragged() {
            compare(list.interactive, true)
            var menu = open(findChild(list, "row4"))
            compare(list.interactive, false)
            close(menu)
            compare(list.interactive, true)
        }

        function test_strip_scrolls_the_page() {
            page.visible = true
            list.visible = false
            var menu = open(findChild(strip, "cell1"))
            compare(page.contentY, 480 + menu.height - 500)
            close(menu)
            compare(page.contentY, 0)
            page.visible = false
            list.visible = true
        }
    }
}
