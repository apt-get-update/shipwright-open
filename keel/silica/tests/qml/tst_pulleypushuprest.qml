// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// As in Silica, PulleyMenuLogic never moves a view to a push-up menu's rest
// position: a view resting there stays put when the content grows (the
// rest moves away with the content end), and still opens at its top.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    Component {
        id: growing
        SilicaFlickable {
            width: root.width
            height: root.height
            contentHeight: col.height
            property alias rows: rep.model
            property alias menu: pushUp
            PushUpMenu { id: pushUp; MenuItem { text: "Item" } }
            Column {
                id: col
                width: parent.width
                Repeater { id: rep; model: 40; Label { text: "row " + index; height: Theme.itemSizeSmall } }
            }
        }
    }

    TestCase {
        name: "PulleyPushUpRest"
        when: windowShown

        function test_view_at_rest_stays_when_content_grows() {
            var f = createTemporaryObject(growing, root)
            tryVerify(function() { return f.contentHeight > f.height * 2 })
            tryCompare(f, "moving", false)
            f.contentY = f.menu._inactivePosition
            var rest = f.contentY
            verify(rest > f.originY)
            f.rows = 60
            tryVerify(function() { return f.menu._inactivePosition > rest + 1 })
            wait(50)
            compare(f.contentY, rest, "not pulled to the new end")
            verify(!f.menu.active)
        }

        function test_still_opens_at_the_top() {
            var f = createTemporaryObject(growing, root, { rows: 0 })
            tryCompare(f, "contentY", f.originY)
            f.rows = 60
            tryVerify(function() { return f.contentHeight > f.height * 2 })
            wait(50)
            compare(f.contentY, f.originY, "the page opens at its top, not at the push-up menu")
        }
    }
}
