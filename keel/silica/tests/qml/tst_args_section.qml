// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ExpandingSection's title when the section is open: beside the arrow, at the
// left of its own row.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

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

    // Away from the left edge, so that the section's parent and the title's
    // parent do not start at the same place.
    Item {
        x: 60
        width: 480
        height: 400
        ExpandingSectionGroup {
            id: group
            x: 20
            width: 400
            ExpandingSection {
                id: section
                title: "Section"
                content.sourceComponent: Component { Item { width: 1; height: 100 } }
            }
        }
    }

    TestCase {
        name: "SectionTitle"
        when: windowShown

        function init() {
            failOnWarning(/TypeError|ReferenceError|[Cc]annot anchor/)
        }

        function findTitle(item) {
            if (item.hasOwnProperty("truncationMode") && item.text === section.title)
                return item
            for (var i = 0; i < item.children.length; ++i) {
                var found = findTitle(item.children[i])
                if (found)
                    return found
            }
            return null
        }

        // An open section has its arrow on the left, then its title.
        function test_openSectionTitle() {
            var title = findTitle(section)
            verify(title)
            section.expanded = false
            var arrows = []
            for (var i = 0; i < title.parent.children.length; ++i) {
                if (String(title.parent.children[i].source).indexOf("icon-m-right") !== -1)
                    arrows.push(title.parent.children[i])
            }
            compare(arrows.length, 1)
            tryCompare(title.anchors, "leftMargin", section.leftMargin + arrows[0].width + Theme.paddingSmall)
            verify(title.anchors.leftMargin > 0)

            section.expanded = true
            tryCompare(title, "x", title.anchors.leftMargin)
            fuzzyCompare(arrows[0].x, section.leftMargin, 0.01)
            tryCompare(arrows[0], "opacity", 1.0)

            section.expanded = false
            tryCompare(title, "x", title.parent.width - title.anchors.rightMargin - title.width)
        }
    }
}
