// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A page drag that turns back twice before the finger lifts ends as any
// other: the page stack has no drag direction left afterwards.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

ApplicationWindow {
    id: root
    width: 540
    height: 960

    initialPage: Component { Page { } }
    Component { id: pageComponent; Page { } }

    TestCase {
        name: "ListsPageStackDrag"
        when: windowShown

        function init() {
            failOnWarning(/Binding loop/)
            Private.Config._keelImmediatePageTransitions = false
        }

        function test_turning_back_twice_data() {
            return [{ tag: "one way", x: [200, 320] },
                    { tag: "forward first", x: [300, 100, 450, 270] },
                    { tag: "back first", x: [200, 400, 100, 280] }]
        }

        function test_turning_back_twice(data) {
            var stack = root.pageStack
            tryVerify(function() { return stack.currentPage })
            while (stack.depth > 1)
                stack.pop(undefined, PageStackAction.Immediate)
            var page = stack.push(pageComponent, {}, PageStackAction.Immediate)
            verify(stack.pushAttached(pageComponent))
            tryCompare(stack, "busy", false)
            verify(stack.backNavigation && stack.forwardNavigation)

            mousePress(root, data.x[0], 500)
            for (var i = 1; i < data.x.length; ++i) {
                for (var k = 1; k <= 8; ++k)
                    mouseMove(root, data.x[i - 1] + (data.x[i] - data.x[i - 1]) * k / 8, 500, 16)
                verify(stack.dragDirection !== PageNavigation.NoDirection, "dragged")
            }
            mouseRelease(root, data.x[data.x.length - 1], 500)
            compare(stack.dragDirection, PageNavigation.NoDirection)
            compare(stack.dragInvalidated, false)
            compare(page.__stack_container.navigationPending, PageNavigation.NoNavigation)
            // Too short a drag to leave: the page goes back to its place.
            tryCompare(page.__stack_container, "dragOffset", 0)
            compare(stack.currentPage, page)
        }
    }
}
