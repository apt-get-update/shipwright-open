// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// EnterKey filters its editor, emits clicked() on the release of
// Return/Enter and never
// consumes the key: a single-line editor still gets it (accepted), the
// next-field flow moves focus once, and a TextArea still gets its new line.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property int clicks: 0
    property int secondClicks: 0
    property int areaClicks: 0

    Column {
        width: parent.width
        TextField {
            id: first
            EnterKey.onClicked: { root.clicks++; second.focus = true }
        }
        TextField {
            id: second
            EnterKey.onClicked: { root.secondClicks++; first.focus = true }
        }
        TextArea {
            id: area
            width: parent.width
            EnterKey.onClicked: root.areaClicks++
        }
    }

    SignalSpy { id: firstAccepted; target: first._editor; signalName: "accepted" }
    SignalSpy { id: secondAccepted; target: second._editor; signalName: "accepted" }

    TestCase {
        name: "EnterKeyConsume"
        when: windowShown

        function init() {
            root.clicks = 0
            root.secondClicks = 0
            root.areaClicks = 0
            firstAccepted.clear()
            secondAccepted.clear()
        }

        function test_return_reaches_editor() {
            first.forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(root.clicks, 1)
            verify(second._editor.activeFocus)
            compare(root.secondClicks, 0)
            compare(firstAccepted.count, 1)
            compare(secondAccepted.count, 0)
        }

        // Field 2 sends focus back to field 1: one Return, one clicked().
        function test_wrap_around_clicks_once() {
            second.forceActiveFocus()
            keyClick(Qt.Key_Enter)
            compare(root.secondClicks, 1)
            compare(root.clicks, 0)
            verify(first._editor.activeFocus)
            compare(secondAccepted.count, 1)
            compare(firstAccepted.count, 0)
        }

        function test_textarea_gets_new_line() {
            area.text = "ab"
            area.forceActiveFocus()
            area.cursorPosition = 2
            keyClick(Qt.Key_Return)
            compare(root.areaClicks, 1)
            compare(area.text, "ab\n")
        }

        // clicked() comes with the key's release, not its press; the
        // editor still gets the press (accepted).
        function test_clicked_on_release() {
            first.forceActiveFocus()
            keyPress(Qt.Key_Return)
            compare(root.clicks, 0)
            compare(firstAccepted.count, 1)
            keyRelease(Qt.Key_Return)
            compare(root.clicks, 1)
            verify(second._editor.activeFocus)
        }

        function test_disabled_does_not_click() {
            KeelEnterKeyHelper.attachedTo(first).enabled = false
            first.forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(root.clicks, 0)
            compare(firstAccepted.count, 1)
            KeelEnterKeyHelper.attachedTo(first).enabled = true
        }
    }
}
