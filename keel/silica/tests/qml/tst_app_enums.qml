// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The numbers of Dock and PageStackAction are Silica's, for code that
// stores or writes the number; and the page stack still tells Push, Replace
// and Pop from Animated and Immediate, which share numbers with them.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { objectName: "first" } }
    }

    Component { id: pageComponent; Page { objectName: "page" } }
    Component { id: targetComponent; Page { objectName: "target" } }
    Component {
        id: dialogComponent
        Dialog { acceptDestination: targetComponent }
    }

    DockedPanel { id: panel; width: root.width; height: 100; dock: Dock.Bottom }

    TestCase {
        name: "AppEnums"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            tryVerify(function() { return win.pageStack.depth > 0 && !win.pageStack.busy })
        }

        function cleanup() {
            while (win.pageStack.depth > 1) {
                win.pageStack.pop(undefined, PageStackAction.Immediate)
                tryCompare(win.pageStack, "busy", false)
            }
        }

        function test_dock() {
            compare(Dock.Left, 0)
            compare(Dock.Top, 1)
            compare(Dock.Right, 2)
            compare(Dock.Bottom, 3)
        }

        function test_pageStackAction() {
            compare(PageStackAction.Push, 0)
            compare(PageStackAction.Replace, 1)
            compare(PageStackAction.Pop, 2)
            compare(PageStackAction.Animated, 0)
            compare(PageStackAction.Immediate, 1)
        }

        // Panels docked by number.
        function test_dockByNumber() {
            panel.dock = 3
            compare(panel._isVertical, true)
            panel.dock = 0
            compare(panel._isVertical, false)
            panel.dock = 1
            compare(panel._isVertical, true)
            panel.dock = 2
            compare(panel._isVertical, false)
        }

        // A dialog's accept action, by its number: Push, Replace, Pop.
        function test_acceptAction_data() {
            return [
                { tag: "push", action: 0, depth: 4, top: "target" },
                { tag: "replace", action: 1, depth: 3, top: "target" },
                { tag: "pop", action: 2, depth: 1, top: "first" }
            ]
        }
        function test_acceptAction(data) {
            var first = win.pageStack.currentPage
            win.pageStack.push(pageComponent, {}, PageStackAction.Immediate)
            tryCompare(win.pageStack, "busy", false)
            var props = { acceptDestinationAction: data.action }
            if (data.action === 2)
                props.acceptDestination = first
            var dialog = win.pageStack.push(dialogComponent, props, PageStackAction.Immediate)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, 3)
            dialog.accept()
            tryVerify(function() {
                return !win.pageStack.busy && win.pageStack.currentPage.objectName === data.top
            }, 3000)
            compare(win.pageStack.depth, data.depth)
        }
    }
}
