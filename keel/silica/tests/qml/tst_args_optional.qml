// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Silica's functions called with arguments left out, as Qt 5 allowed: a
// missing argument is `undefined`. A function with typed arguments that is
// compiled to C++ is not run at all by newer Qt 6 releases when one is
// missing: no error, no effect. The pulley menus' close() is in tst_pulley.qml.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    // As in an app's main.qml: the pages see them through the context.
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { } }
    }

    Component { id: pageComponent; Page { } }
    Component { id: dialogComponent; Dialog { } }
    Component {
        id: panelComponent
        DockedPanel { width: 540; height: 100; dock: Dock.Bottom }
    }
    Component {
        id: drawerComponent
        Drawer { width: 540; height: 400 }
    }
    Component {
        id: listItemComponent
        ListItem {
            width: 540
            contentHeight: 100
            menu: Component { ContextMenu { MenuItem { text: "one" } } }
        }
    }
    Component { id: gridItemComponent; GridItem { width: 270; height: 270 } }
    Component { id: contextMenuComponent; ContextMenu { MenuItem { text: "one" } } }
    Component { id: popupComponent; RemorsePopup { } }
    Component { id: remorseItemComponent; RemorseItem { } }
    Component { id: sectionsComponent; ExpandingSectionGroup { ExpandingSection { } } }
    Component { id: menuItemComponent; MenuItem { text: "item" } }
    Component { id: dismissComponent; Private.DismissAnimation { } }
    Component { id: itemComponent; Item { width: 100; height: 40 } }

    TestCase {
        name: "OptionalArguments"
        when: windowShown

        property Item page

        function init() {
            failOnWarning(/TypeError|ReferenceError|Insufficient arguments/)
            Private.Config._keelImmediatePageTransitions = true
            tryCompare(win.pageStack, "busy", false)
            if (win.pageStack.depth > 1)
                win.pageStack.pop(win.pageStack.find(function(p) { return !win.pageStack.previousPage(p) }),
                                  PageStackAction.Immediate)
            compare(win.pageStack.depth, 1)
            page = win.pageStack.currentPage
            verify(page)
        }

        function cleanupTestCase() {
            Private.Config._keelImmediatePageTransitions = false
        }

        function test_dockedPanel() {
            var panel = createTemporaryObject(panelComponent, page)
            compare(panel.open, false)
            panel.show()
            compare(panel.open, true)
            panel.hide()
            compare(panel.open, false)
        }

        // The same as a signal's handler: the signal has no argument to give.
        function test_dockedPanel_connected() {
            var panel = createTemporaryObject(panelComponent, page)
            var item = createTemporaryObject(menuItemComponent, page)
            item.delayedClick.connect(panel.show)
            item.delayedClick()
            compare(panel.open, true)
        }

        function test_drawer() {
            var drawer = createTemporaryObject(drawerComponent, page)
            compare(drawer.open, false)
            drawer.show()
            compare(drawer.open, true)
            drawer.hide()
            compare(drawer.open, false)
        }

        function test_listItem_remorseDelete() {
            var item = createTemporaryObject(listItemComponent, page)
            var called = 0
            var remorse = item.remorseDelete(function() { called++ })
            verify(remorse)
            compare(remorse.pending, true)
            compare(remorse._timeout, 4000)
            remorse.trigger()
            tryVerify(function() { return called === 1 })
        }

        function test_gridItem_remorseDelete() {
            var item = createTemporaryObject(gridItemComponent, page)
            var called = 0
            var remorse = item.remorseDelete(function() { called++ })
            verify(remorse)
            compare(remorse.pending, true)
            remorse.trigger()
            tryVerify(function() { return called === 1 })
        }

        function test_listItem_remorseAction() {
            var item = createTemporaryObject(listItemComponent, page)
            var remorse = item.remorseAction("Deleting", function() { })
            verify(remorse)
            compare(remorse.text, "Deleting")
            compare(remorse._timeout, 4000)
            remorse.cancel()
        }

        function test_listItem_animateRemoval() {
            var item = createTemporaryObject(listItemComponent, page)
            compare(item.opacity, 1.0)
            item.animateRemoval()
            tryCompare(item, "opacity", 0.0)
        }

        function test_listItem_menu() {
            var item = createTemporaryObject(listItemComponent, page)
            var menu = item.openMenu()
            verify(menu)
            compare(menu.active, true)
            item.closeMenu()
            menu = item.showMenu()
            verify(menu)
            compare(menu.active, true)
            item.closeMenu()
        }

        function test_contextMenu_open() {
            var menu = createTemporaryObject(contextMenuComponent, page)
            ignoreWarning(/show is deprecated/)
            menu.open()
            compare(menu.active, false)
            menu.show()
            compare(menu.active, false)
        }

        function test_expandingSectionGroup() {
            var group = createTemporaryObject(sectionsComponent, page, { width: 540 })
            compare(group.indexOfSection(), -1)
        }

        function test_remorse() {
            var remorse = Remorse.popupAction(page, "Clearing", function() { })
            verify(remorse)
            compare(remorse._timeout, 4000)
            remorse.cancel()

            var popup = createTemporaryObject(popupComponent, page)
            popup.execute()
            compare(popup.text, "")
            compare(popup.active, true)
            popup.cancel()

            var item = createTemporaryObject(itemComponent, page)
            remorse = Remorse.itemAction(item)
            verify(remorse)
            compare(remorse.text, "")
            compare(remorse._timeout, 4000)
            remorse.cancel()

            var remorseItem = createTemporaryObject(remorseItemComponent, page)
            remorseItem.execute(item, "Deleting")
            compare(remorseItem.text, "Deleting")
            compare(remorseItem._timeout, 4000)
            remorseItem.cancel()
        }

        function test_dismissAnimation() {
            var animation = createTemporaryObject(dismissComponent, page)
            var item = createTemporaryObject(itemComponent, page, { x: Theme.itemSizeMedium + 10 })
            compare(animation.animate(item, 0, 500), true)
            compare(animation.running, true)
            animation.stop()
            item.x = 1
            compare(animation.animate(item, 0, 500), false)
            animation.stop()
        }

        function test_dialog_open() {
            var dialog = createTemporaryObject(dialogComponent, root)
            dialog.open()
            compare(win.pageStack.depth, 2)
            verify(win.pageStack.currentPage === dialog)
            dialog.close()
            compare(win.pageStack.depth, 1)
            verify(win.pageStack.currentPage === page)
        }

        function test_pageStack() {
            var second = win.pageStack.push(pageComponent)
            verify(second)
            verify(win.pageStack.previousPage() === page)
            compare(win.pageStack.nextPage(), null)
            var attached = win.pageStack.pushExtra(pageComponent)
            verify(attached)
            verify(win.pageStack.nextPage() === attached)
            win.pageStack.navigateForward()
            verify(win.pageStack.currentPage === attached)
            win.pageStack.navigateBack()
            verify(win.pageStack.currentPage === second)
            win.pageStack._navigateForward()
            verify(win.pageStack.currentPage === attached)
            win.pageStack._navigateBack()
            verify(win.pageStack.currentPage === second)
            win.pageStack.popAttached()
            compare(win.pageStack.nextPage(), null)
            verify(win.pageStack.pop() === second)
            compare(win.pageStack.depth, 1)

            var dialog = win.pageStack.openDialog(dialogComponent)
            verify(dialog)
            verify(win.pageStack.currentPage === dialog)
            dialog = win.pageStack.replaceWithDialog(dialogComponent)
            verify(dialog)
            verify(win.pageStack.currentPage === dialog)
            compare(win.pageStack.depth, 2)
        }

        // A page that enters while its last transition still has to be ended
        // ends that one first, and says so.
        function test_pageStack_resetPending() {
            Private.Config._keelImmediatePageTransitions = false
            var second = win.pageStack.push(pageComponent)
            var container = second.__stack_container
            verify(container)
            compare(container.status, PageStatus.Activating)
            container.animation.complete()
            compare(container.status, PageStatus.Activating)
            container.resetPending()
            compare(container.status, PageStatus.Active)
        }
    }
}
