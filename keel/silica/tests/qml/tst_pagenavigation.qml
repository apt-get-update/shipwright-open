// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PageNavigation (Sailfish.Silica 1.0): Silica's enum holder for page
// navigation, a native type that QML cannot create. Its values, and
// PageStackBase's navigationStyle typed with its Style enum.
// Clean-room, from Keel's Silica specification (page stack, enum holders).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

TestCase {
    name: "PageNavigation"

    Component { id: baseComponent; Private.PageStackBase { width: 540; height: 960 } }

    function test_navigation_values() {
        compare(PageNavigation.NoNavigation, 0)
        compare(PageNavigation.None, 0)
        compare(PageNavigation.Back, 1)
        compare(PageNavigation.Forward, 2)
    }

    function test_direction_values() {
        compare(PageNavigation.NoDirection, 0)
        compare(PageNavigation.Up, 1)
        compare(PageNavigation.Down, 2)
        compare(PageNavigation.Left, 3)
        compare(PageNavigation.Right, 4)
    }

    function test_style_values() {
        compare(PageNavigation.Horizontal, 0)
        compare(PageNavigation.Vertical, 1)
    }

    // An enum holder: `PageNavigation {}` is refused.
    function test_not_creatable() {
        var created = null
        try {
            created = Qt.createQmlObject("import Sailfish.Silica 1.0; PageNavigation {}", this)
        } catch (e) {
            created = null
        }
        compare(created, null)
    }

    // navigationStyle is the Style enum, not an int: it takes the key's
    // name, and starts Horizontal.
    function test_navigation_style_is_the_style_enum() {
        var stack = createTemporaryObject(baseComponent, this)
        compare(stack.navigationStyle, PageNavigation.Horizontal)
        compare(stack.horizontalNavigationStyle, true)
        stack.navigationStyle = "Vertical"
        compare(stack.navigationStyle, PageNavigation.Vertical)
        compare(stack.horizontalNavigationStyle, false)
        stack.navigationStyle = PageNavigation.Horizontal
        compare(stack.navigationStyle, 0)
        compare(stack.horizontalNavigationStyle, true)
    }
}
