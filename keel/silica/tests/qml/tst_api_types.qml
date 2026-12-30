// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Types that `import Sailfish.Silica 1.0` alone gives, as in Silica:
// InverseMouseArea (its signals with the point), VerticalAutoScroll,
// HorizontalAutoScroll and BounceEffect. Sailfish.Silica.private has them too:
// the same types.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as S
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    // Not an app's file: this one imports the private module, so the types
    // are made from text with the public import alone.
    readonly property string imports: "import QtQuick 2.6\nimport Sailfish.Silica 1.0\n"

    TestCase {
        name: "ApiTypes"
        when: windowShown

        function init() { failOnWarning(/.?/) }

        function make(body) {
            var o = createTemporaryQmlObject(root.imports + body, root)
            verify(o)
            return o
        }

        function test_inverseMouseArea() {
            var o = make("Item { width: 540; height: 960; property var log: [];"
                         + " InverseMouseArea { x: 100; y: 100; width: 50; height: 50;"
                         + " onPressedOutside: function(x, y) { log = log.concat([['pressed', x, y]]) }"
                         + " onClickedOutside: function(x, y) { log = log.concat([['clicked', x, y]]) } } }")
            mousePress(o, 300, 400)
            mouseRelease(o, 304, 402)
            compare(o.log, [["pressed", 300, 400], ["clicked", 304, 402]])
            o.log = []
            // Inside it: nothing.
            mouseClick(o, 120, 120)
            compare(o.log, [])
        }

        // The names of the signals' parameters, for a handler that uses them.
        function test_inverseMouseAreaNames() {
            ignoreWarning(/Parameter "mouseX" is not declared/)
            var o = make("Item { width: 540; height: 960; property var at;"
                         + " InverseMouseArea { width: 50; height: 50;"
                         + " onPressedOutside: at = [mouseX, mouseY] } }")
            mouseClick(o, 300, 400)
            compare(o.at, [300, 400])
        }

        function test_autoScroll() {
            var o = make("SilicaFlickable { width: 540; height: 300; contentHeight: 2000; property alias item: i;"
                         + " Item { id: i; y: 1000; width: 100; height: 40; VerticalAutoScroll.animated: false;"
                         + " VerticalAutoScroll.keepVisible: true;"
                         + " VerticalAutoScroll.bottomMargin: 10; HorizontalAutoScroll.leftMargin: 3 } }")
            o.item.height = 50
            tryCompare(o, "contentY", 1000 + 50 + 10 - 300)
        }

        // One type under both module names, so one attached object on an item.
        function test_autoScrollIsOne() {
            verify(S.VerticalAutoScroll !== undefined)
            verify(root.S.VerticalAutoScroll === root.Private.VerticalAutoScroll)
            verify(root.S.HorizontalAutoScroll === root.Private.HorizontalAutoScroll)
            verify(root.S.VerticalAutoScroll !== root.S.HorizontalAutoScroll)
        }

        function test_bounceEffect() {
            var o = make("SilicaFlickable { id: f; width: 540; height: 300; contentHeight: 2000;"
                         + " property QtObject bounce: BounceEffect { flickable: f } }")
            compare(o.bounce.active, false)
            compare(o.bounce.difference, 0)
            compare(o.bounce.flickable, o)
        }
    }
}
