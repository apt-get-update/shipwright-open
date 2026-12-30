// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PageStackBase is a type of Sailfish.Silica, as in Silica, and the page
// stack goes on working on the native one.
import QtQuick
import QtTest
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page { } }
    }

    TestCase {
        name: "ListsPageStackBase"
        when: windowShown

        function make(imports, body) {
            var o = createTemporaryQmlObject("import QtQuick 2.6\n" + imports + "\n" + body, root)
            verify(o)
            return o
        }

        function test_public_data() {
            return [{ tag: "silica", imports: "import Sailfish.Silica 1.0" },
                    { tag: "with private", imports: "import Sailfish.Silica 1.0\nimport Sailfish.Silica.private 1.0" }]
        }

        function test_public(data) {
            var stack = make(data.imports, "PageStackBase { width: 300; navigationStyle: PageNavigation.Vertical;"
                             + " property int presses; onPressed: ++presses }")
            compare(stack.busy, false)
            compare(stack.depth, 0)
            compare(stack.backNavigation, true)
            compare(stack.navigationStyle, PageNavigation.Vertical)
            compare(stack.pressed, false)
            verify(stack.palette.primaryColor !== undefined)
            verify(stack.resolveImportPage !== undefined)
            stack._ongoingTransitionCount = 1
            compare(stack.busy, true)
        }

        function test_page_stack() {
            tryVerify(function() { return win.pageStack.currentPage })
            compare(win.pageStack.depth, 1)
            verify(String(win.pageStack).indexOf("PageStack") === 0, String(win.pageStack))
        }
    }
}
