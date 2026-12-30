// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// A page with vertical navigation that is popped fades out while it slides, and
// the transition ends with the fade.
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

    Component {
        id: verticalPage
        Page { navigationStyle: PageNavigation.Vertical }
    }

    TestCase {
        name: "VerticalPop"
        when: windowShown

        function init() {
            failOnWarning(/TypeError|ReferenceError/)
        }

        // A page that slides down fades out on the way, and the transition
        // ends when nothing of it is left to see.
        function test_verticalPopEndsWithTheFade() {
            var immediate = Private.Config._keelImmediatePageTransitions
            Private.Config._keelImmediatePageTransitions = true
            var below = win.pageStack.currentPage.__stack_container
            var page = win.pageStack.push(verticalPage)
            tryCompare(win.pageStack, "busy", false)
            Private.Config._keelImmediatePageTransitions = false

            var container = page.__stack_container
            verify(container)
            var runningAtZero
            var fades = 0
            container.opacityChanged.connect(function() {
                if (container.opacity > 0 && container.opacity < 1)
                    ++fades
                // After the page stack's own handler.
                if (container.opacity === 0 && runningAtZero === undefined)
                    runningAtZero = below.animationRunning
            })
            win.pageStack.pop()
            compare(below.animationRunning, true)
            tryVerify(function() { return runningAtZero !== undefined })
            Private.Config._keelImmediatePageTransitions = immediate
            verify(fades > 0)
            compare(runningAtZero, false)
            tryCompare(win.pageStack, "busy", false)
            compare(win.pageStack.depth, 1)
            compare(below.status, PageStatus.Active)
            compare(below.dragOffset, 0)
            compare(below.opacity, 1.0)
        }
    }
}
