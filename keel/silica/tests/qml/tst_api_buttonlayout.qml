// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ButtonLayout as in Silica: Theme.paddingLarge between the buttons, the page
// margins kept free, balanced rows, widths raised to Theme's button widths,
// and only Buttons laid out.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 2000
    height: 1200

    // What `n` buttons of `size` in a row need of a layout.
    function widthFor(n, size) {
        return n * size + (n - 1) * Theme.paddingLarge + 2 * Theme.horizontalPageMargin
    }

    TestCase {
        name: "ApiButtonLayout"
        when: windowShown

        readonly property real small: Theme.buttonWidthSmall
        readonly property real gap: Theme.paddingLarge

        function init() { failOnWarning(/.?/) }

        // A ButtonLayout in a parent `width` wide, with `bodies` as children.
        function make(width, bodies, properties) {
            var parent = createTemporaryQmlObject("import QtQuick 2.6\nimport Sailfish.Silica 1.0\n"
                + "Item { width: " + width + "; property alias layout: l; ButtonLayout { id: l; "
                + (properties || "") + "\n" + bodies.join("\n") + "\n} }", root)
            verify(parent)
            tryVerify(function() { return parent.layout.implicitHeight > 0 })
            wait(20)
            return parent.layout
        }

        function buttons(n) {
            var out = []
            for (var i = 0; i < n; ++i)
                out.push("Button { text: '" + i + "' }")
            return out
        }

        // How many buttons are in each row, from the top.
        function shape(layout) {
            var rows = {}
            for (var i = 0; i < layout.children.length; ++i) {
                var y = layout.children[i].y
                rows[y] = (rows[y] || 0) + 1
            }
            return Object.keys(rows).sort(function(a, b) { return a - b }).map(function(y) { return rows[y] }).join(" ")
        }

        function test_defaults() {
            var layout = make(900, buttons(1))
            compare(layout.columnSpacing, Theme.paddingLarge)
            compare(layout.rowSpacing, Theme.paddingLarge)
            compare(layout.preferredWidth, Theme.buttonWidthSmall)
            // As wide as its parent.
            compare(layout.implicitWidth, 900)
            layout.parent.width = 700
            compare(layout.implicitWidth, 700)
            compare(layout.width, 700)
        }

        function test_margins() {
            var layout = make(widthFor(2, small), buttons(2))
            compare(shape(layout), "2")
            compare(layout.children[0].x, Theme.horizontalPageMargin)
            compare(layout.children[1].x, Theme.horizontalPageMargin + small + gap)
            compare(layout.children[1].width, small)
            layout = make(widthFor(2, small) - 2, buttons(2))
            compare(shape(layout), "1 1")
            compare(layout.children[1].y, layout.children[0].height + gap)
            // Whole pixels, on the full width.
            layout = make(widthFor(2, small) + 1, buttons(2))
            compare(layout.children[0].x, Math.round(layout.children[0].x))
            fuzzyCompare(layout.children[0].x, Theme.horizontalPageMargin, 1)
        }

        function test_balanced_data() {
            return [
                { tag: "3 where 2 fit", fit: 2, count: 3, rows: "1 1 1" },
                { tag: "4 where 2 fit", fit: 2, count: 4, rows: "2 2" },
                { tag: "3 where 3 fit", fit: 3, count: 3, rows: "3" },
                { tag: "4 where 3 fit", fit: 3, count: 4, rows: "2 2" },
                { tag: "5 where 3 fit", fit: 3, count: 5, rows: "1 1 1 1 1" },
                { tag: "6 where 4 fit", fit: 4, count: 6, rows: "3 3" }
            ]
        }

        function test_balanced(data) {
            var layout = make(widthFor(data.fit, small), buttons(data.count))
            compare(shape(layout), data.rows)
            for (var i = 0; i < data.count; ++i)
                compare(layout.children[i].width, small)
        }

        // A wide button makes its row the shortest.
        function test_shortestRow() {
            var bodies = buttons(4)
            bodies[3] = "Button { implicitWidth: Theme.buttonWidthLarge }"
            var layout = make(widthFor(2, small), bodies)
            compare(shape(layout), "1 1 1 1")
        }

        function test_newLine() {
            var bodies = buttons(4)
            bodies[1] = "Button { text: 'b'; ButtonLayout.newLine: true }"
            var layout = make(widthFor(4, small), bodies)
            compare(shape(layout), "1 3")
        }

        function test_widths_data() {
            return [
                { tag: "small", implicit: small - 20, width: small },
                { tag: "to medium", implicit: small + 1, width: Theme.buttonWidthMedium },
                { tag: "to large", implicit: Theme.buttonWidthMedium + 1, width: Theme.buttonWidthLarge },
                { tag: "above large", implicit: Theme.buttonWidthLarge + 7, width: Theme.buttonWidthLarge + 7 }
            ]
        }

        function test_widths(data) {
            var layout = make(1500, ["Button { implicitWidth: " + data.implicit + " }"])
            compare(layout.children[0].width, data.width)
        }

        // Neighbouring rows of as many buttons are as wide as the widest.
        function test_sharedWidth() {
            var bodies = buttons(4)
            bodies[3] = "Button { implicitWidth: Theme.buttonWidthMedium }"
            var layout = make(widthFor(2, Theme.buttonWidthMedium), bodies)
            compare(shape(layout), "2 2")
            compare(layout.children[0].width, Theme.buttonWidthMedium)
            compare(layout.children[3].width, Theme.buttonWidthMedium)
        }

        function test_onlyButtons() {
            var layout = make(widthFor(2, small),
                              ["Button { }", "Label { x: 7; y: 9; width: 30; text: 'a' }", "SecondaryButton { }"])
            compare(layout.children[1].x, 7)
            compare(layout.children[1].y, 9)
            compare(layout.children[1].width, 30)
            compare(layout.children[0].y, 0)
            compare(layout.children[2].y, 0)
            compare(layout.children[2].x, layout.children[0].x + small + gap)
        }

        function test_extraSmall() {
            var extraSmall = Theme.buttonWidthExtraSmall
            var property = "preferredWidth: Theme.buttonWidthExtraSmall"
            var layout = make(widthFor(3, extraSmall), buttons(3), property)
            compare(shape(layout), "3")
            compare(layout.children[0].preferredWidth, extraSmall)
            compare(layout.children[0].width, extraSmall)
            // Too narrow for three: the second above the two others.
            layout = make(widthFor(3, extraSmall) - 2, buttons(3), property)
            compare(layout.children[1].y, 0)
            compare(layout.children[1].width, small)
            fuzzyCompare(layout.children[1].x + small / 2, layout.width / 2, 1)
            compare(layout.children[0].y, layout.children[1].height + gap)
            compare(layout.children[2].y, layout.children[0].y)
            compare(layout.children[0].width, extraSmall)
            compare(layout.children[2].x, layout.children[0].x + extraSmall + gap)
            // Their own default again.
            layout.preferredWidth = small
            tryCompare(layout.children[0], "preferredWidth", small)
        }

        function test_iconsLineUp() {
            var body = "Button { text: 'a'; icon.source: 'image://theme/icon-m-add' }"
            var layout = make(widthFor(2, small), [body, body])
            compare(findChild(layout.children[0], "contentRow").alignLeft, false)
            layout = make(widthFor(2, small) - 2, [body, body])
            var first = findChild(layout.children[0], "contentRow")
            compare(first.alignLeft, true)
            compare(findChild(layout.children[1], "contentRow").alignLeft, true)
            verify(first.x < (small - first.width) / 2)
            compare(findChild(layout.children[1], "contentRow").x, first.x)
            // The second loses its icon: nothing to line up with.
            layout.children[1].icon.source = ""
            tryCompare(first, "alignLeft", false)
            fuzzyCompare(first.x, (small - first.width) / 2, 1)
        }
    }
}
