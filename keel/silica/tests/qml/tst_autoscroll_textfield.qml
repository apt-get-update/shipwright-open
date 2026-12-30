// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A text field that has the focus stays in view, all of it, its label
// included: when it gets the focus and when the view gets smaller.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    SilicaFlickable {
        id: view
        width: parent.width
        height: 320
        contentHeight: 2000

        TextField {
            id: field
            y: 600
            width: parent.width
            label: "Name"
            text: "Keel"
        }
        TextArea {
            id: area
            y: 1200
            width: parent.width
            label: "Notes"
        }
    }

    SignalSpy { id: moves; target: view; signalName: "contentYChanged" }

    TestCase {
        name: "AutoScrollTextField"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            field.focus = false
            area.focus = false
            area.text = ""
            view.height = 320
            wait(150)
            view.contentY = 0
            verify(field.height > 0)
            verify(field.height < 200)
        }

        function foot(item) { return item.y + item.height }

        // Where the view shows the cursor's line but not the field's foot.
        function showHalf(item) {
            view.contentY = foot(item) - view.height - Math.round(item._bottomMargin / 2) - 4
            verify(item._bottomMargin > 8)
        }

        function test_focus_brings_in_the_whole_field_data() {
            return [ { tag: "field", item: field }, { tag: "area", item: area } ]
        }
        function test_focus_brings_in_the_whole_field(row) {
            showHalf(row.item)
            row.item.forceActiveFocus()
            tryCompare(view, "contentY", foot(row.item) - view.height)
        }

        function test_field_out_of_view() {
            field.forceActiveFocus()
            tryCompare(view, "contentY", foot(field) - view.height)
        }

        function test_field_in_view_stays() {
            view.contentY = 500
            field.forceActiveFocus()
            wait(300)
            compare(view.contentY, 500)
        }

        function test_view_gets_smaller() {
            view.contentY = foot(field) - view.height
            field.forceActiveFocus()
            wait(300)
            compare(view.contentY, foot(field) - 320)
            moves.clear()
            view.height = 200
            tryCompare(view, "contentY", foot(field) - 200)
            wait(150)
            compare(moves.count, 1)
        }

        function test_not_asked_for() {
            field.autoScrollEnabled = false
            field.forceActiveFocus()
            view.height = 200
            wait(300)
            compare(view.contentY, 0)
            field.autoScrollEnabled = true
        }

        // The area grows as it is typed in: its foot stays in view.
        function test_typed_lines() {
            area.forceActiveFocus()
            tryCompare(view, "contentY", foot(area) - view.height)
            var before = area.height
            for (var i = 0; i < 3; ++i) {
                keyClick(Qt.Key_A)
                keyClick(Qt.Key_Return)
            }
            verify(area.height > before)
            tryVerify(function() { return Math.abs(view.contentY - (foot(area) - view.height)) < 0.5 })
        }
    }
}
