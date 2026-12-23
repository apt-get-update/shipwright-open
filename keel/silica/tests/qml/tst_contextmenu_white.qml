// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// An open ContextMenu draws its items in the primary colour (white on a dark
// ambience), as in Silica, though its ListItem is highlighted while the menu
// is open: a Silica mouse area (the menu) has its own `highlighted`, false
// until set, and does not take its ancestor's. Only the pressed item turns
// to the highlight colour. A Silica mouse area still passes its own
// highlight down to its labels.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960
    // As in an app's main.qml, where the ApplicationWindow is the root.
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component {
            Page {
                SilicaListView {
                    objectName: "list"
                    anchors.fill: parent
                    model: 4
                    delegate: ListItem {
                        objectName: "row" + index
                        contentHeight: Theme.itemSizeMedium
                        menu: ContextMenu {
                            MenuItem { objectName: "copy"; text: "Copy" }
                            MenuItem { objectName: "delete"; text: "Delete" }
                        }
                    }
                }
            }
        }
    }

    TestCase {
        name: "ContextMenuWhite"
        when: windowShown

        function find(item, name) {
            if (!item)
                return null
            if (item.objectName === name)
                return item
            var kids = item.children || []
            for (var i = 0; i < kids.length; ++i) {
                var r = find(kids[i], name)
                if (r)
                    return r
            }
            if (item.contentItem && item.contentItem !== item)
                return find(item.contentItem, name)
            return null
        }

        function openRow() {
            tryVerify(function() { return win.pageStack.currentPage && !win.pageStack.busy })
            var row = null
            tryVerify(function() { row = find(win.pageStack.currentPage, "row1"); return row !== null })
            row.openMenu()
            tryVerify(function() { return row.menuOpen && !row._menuItem._displayHeightAnimating })
            return row
        }

        function closeRow(row) {
            row.closeMenu()
            tryVerify(function() { return !row.menuOpen })
            wait(300)
        }

        // --- the rule: a Silica mouse area's highlight is its own ---

        function test_mouse_area_does_not_follow_ancestor() {
            var a = Qt.createQmlObject("import Sailfish.Silica 1.0; import Sailfish.Silica.private 1.0 as P; "
                                       + "BackgroundItem { highlighted: true; property alias inner: m; "
                                       + "property alias label: l; P.SilicaMouseArea { id: m; "
                                       + "Label { id: l; text: \"x\" } } }", root)
            compare(a.highlighted, true)
            verify(a.inner.highlighted !== undefined)
            compare(a.inner.highlighted, false)
            compare(a.label.highlighted, false) // follows the inner mouse area
            a.inner.highlighted = true
            compare(a.label.highlighted, true) // still a highlight source
            a.inner.highlighted = false
            compare(a.label.highlighted, false)
            a.highlighted = false
            a.highlighted = true
            compare(a.inner.highlighted, false)
            a.destroy()
        }

        function test_mouse_area_follows_after_reset() {
            var a = Qt.createQmlObject("import Sailfish.Silica 1.0; import Sailfish.Silica.private 1.0 as P; "
                                       + "BackgroundItem { highlighted: true; property alias inner: m; "
                                       + "property alias label: l; P.SilicaMouseArea { id: m; "
                                       + "Label { id: l; text: \"x\" } } }", root)
            compare(a.inner.highlighted, false)
            var changes = 0
            a.inner.highlightedChanged.connect(function() { ++changes })
            a.inner.highlighted = undefined // reset: takes the ancestor's value
            compare(a.inner.highlighted, true)
            compare(changes, 1)
            compare(a.label.highlighted, true) // passed on down
            a.highlighted = false // and follows it from now on
            compare(a.inner.highlighted, false)
            compare(a.label.highlighted, false)
            a.highlighted = true
            compare(a.inner.highlighted, true)
            a.inner.highlighted = false // written again: its own value
            a.highlighted = false
            a.highlighted = true
            compare(a.inner.highlighted, false)
            a.destroy()
        }

        function test_mouse_area_reset_without_source() {
            var m = Qt.createQmlObject("import QtQuick 2.0; import Sailfish.Silica.private 1.0 as P; "
                                       + "P.SilicaMouseArea { highlighted: true }", root)
            compare(m.highlighted, true)
            m.highlighted = undefined // no Control/MouseArea ancestor: false
            compare(m.highlighted, false)
            m.destroy()
        }

        // --- a Silica mouse area is a focus scope ---

        function test_mouse_area_is_focus_scope() {
            var m = Qt.createQmlObject("import QtQuick 2.0; import Sailfish.Silica.private 1.0 as P; "
                                       + "P.SilicaMouseArea { width: 10; height: 10; property alias inner: i; "
                                       + "Item { id: i; focus: true } }", root)
            var other = Qt.createQmlObject("import QtQuick 2.0; Item { }", root)
            m.forceActiveFocus()
            verify(m.inner.activeFocus)
            other.forceActiveFocus()
            verify(!m.inner.activeFocus)
            verify(m.inner.focus) // kept inside the mouse area's scope
            m.forceActiveFocus()
            verify(m.inner.activeFocus)
            other.destroy()
            m.destroy()
        }

        // --- the open menu ---

        function test_menu_items_primary_colour() {
            var row = openRow()
            var menu = row._menuItem
            var copy = find(menu, "copy")
            var del = find(menu, "delete")
            verify(copy !== null && del !== null)
            compare(row.highlighted, true) // the ListItem is highlighted while open
            verify(menu.highlighted !== undefined)
            compare(menu.highlighted, false)
            compare(copy.highlighted, false)
            compare(del.highlighted, false)
            tryVerify(function() { return Qt.colorEqual(copy.color, copy.palette.primaryColor) },
                      1000, "Copy in the primary colour")
            verify(!Qt.colorEqual(copy.color, copy.palette.highlightColor))
            verify(Qt.colorEqual(del.color, del.palette.primaryColor))
            closeRow(row)
        }

        function test_pressed_item_highlight_colour() {
            var row = openRow()
            var menu = row._menuItem
            var copy = find(menu, "copy")
            var del = find(menu, "delete")
            mousePress(copy, copy.width / 2, copy.height / 2)
            tryVerify(function() { return copy.down })
            tryVerify(function() { return Qt.colorEqual(copy.color, copy.palette.highlightColor) },
                      1000, "the pressed item in the highlight colour")
            verify(Qt.colorEqual(del.color, del.palette.primaryColor))
            mouseRelease(copy, copy.width / 2, copy.height / 2)
            tryVerify(function() { return !row.menuOpen })
            wait(300)
        }

        // --- pixels: the brightest text pixel of an item is white ---

        function test_menu_text_pixels_white() {
            var row = openRow()
            var copy = find(row._menuItem, "copy")
            tryVerify(function() { return Qt.colorEqual(copy.color, copy.palette.primaryColor) })
            wait(300)
            var img = grabImage(win)
            var tl = copy.mapToItem(win, 0, 0)
            var best = 0
            var bestB = 0
            for (var y = Math.ceil(tl.y); y < tl.y + copy.height; y += 1) {
                for (var x = Math.ceil(tl.x); x < tl.x + copy.width; x += 1) {
                    var p = img.pixel(x, y)
                    if (p.r + p.g + p.b > best) {
                        best = p.r + p.g + p.b
                        bestB = p.r
                    }
                }
            }
            // White text: red near 1. The highlight colour's red is ~0.5.
            verify(bestB > 0.9, "brightest text pixel red " + bestB)
            closeRow(row)
        }
    }
}
