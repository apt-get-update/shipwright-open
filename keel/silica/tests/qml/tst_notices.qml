// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Notice and Notices (Silica public documentation): one notice shows at a
// time, as Silica's NoticeItem over the window's pages, anchored as asked;
// dismiss() and a tap end it early. A new notice taking the place of the
// one on screen: tst_app_notices.qml.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    width: 540
    height: 960
    property alias pageStack: win.pageStack
    property alias __silica_applicationwindow_instance: win

    ApplicationWindow {
        id: win
        anchors.fill: parent
        initialPage: Component { Page {} }
    }

    Notice {
        id: declared
        text: "Declared notice"
        duration: 200
        anchor: Notice.Top | Notice.Left
    }

    TestCase {
        name: "Notices"
        when: windowShown

        function noticeItems(item) {
            var found = []
            var children = (item || win).children
            for (var i = 0; i < children.length; ++i) {
                if (children[i].notice !== undefined && children[i].applicationWindow !== undefined)
                    found.push(children[i])
                else
                    found = found.concat(noticeItems(children[i]))
            }
            return found
        }

        // The one notice on screen, faded in.
        function shownItem() {
            tryVerify(function() { var n = noticeItems(); return n.length === 1 && n[0].opacity === 1 }, 2000)
            return noticeItems()[0]
        }

        function cleanup() {
            Notices._dismissCurrent()
            tryVerify(function() { return noticeItems().length === 0 }, 2000)
        }

        function test_values() {
            verify(Notice.Short < Notice.Long)
            compare(declared.anchor & Notice.Top, Notice.Top)
            compare(Notice.Center, 0)
        }

        function test_showAndTimeout() {
            Notices.show("First", 150)
            var item = shownItem()
            compare(item.notice.text, "First")
            // The default anchor is the bottom of the window, centred.
            verify(item.y > win.height / 2)
            verify(Math.abs(item.x + item.width / 2 - win.width / 2) < 2)
            verify(item.width > 0 && item.height >= Theme.itemSizeExtraSmall)
            // It goes once its duration has passed.
            tryVerify(function() { return Notices._currentNotice.empty }, 2000)
            tryVerify(function() { return noticeItems().length === 0 }, 2000)
        }

        function test_declaredNoticeAndDismiss() {
            declared.duration = 10000
            declared.show()
            verify(declared._shown)
            var item = shownItem()
            compare(item.notice, declared)
            verify(item.x < win.width / 2 && item.y < win.height / 2)
            declared.dismiss()
            verify(!declared._shown)
            tryVerify(function() { return noticeItems().length === 0 }, 2000)
            // A declared notice can be shown again; it is not destroyed.
            declared.show()
            verify(declared._shown)
            compare(shownItem().notice, declared)
        }

        function test_tapDismisses() {
            Notices.show("Tap me", 10000)
            var item = shownItem()
            mouseClick(item, item.width / 2, item.height / 2)
            compare(Notices._currentNotice.empty, true)
            tryVerify(function() { return noticeItems().length === 0 }, 2000)
        }

        function test_longTextFits() {
            Notices.show("A long notice text that is wider than the window by quite a margin, so it scrolls", 10000)
            var item = shownItem()
            verify(item.width <= win.width)
            verify(item.clip)
        }
    }
}
