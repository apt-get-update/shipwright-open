// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// SlideableBase is a Silica Control, as in Silica: a focus scope, with a
// palette, `highlighted` that starts set (false) and follows its ancestor
// only once reset, and a highlight source for the items under it.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    TextField {
        id: elsewhere
        y: 800
        width: 540
    }

    BackgroundItem {
        id: area
        width: 400
        height: 600
        highlighted: true

        Private.SlideableBase {
            id: view
            width: 400
            height: 600
            Item { id: inView; focus: true }
            Label { id: label; text: "a" }
        }
    }

    TestCase {
        name: "SlideableControl"
        when: windowShown

        function test_has_a_palette() {
            verify(view.palette !== undefined && view.palette !== null)
            verify(view.palette.primaryColor !== undefined)
        }

        function test_is_focus_scope() {
            view.forceActiveFocus()
            verify(inView.activeFocus)
            elsewhere.forceActiveFocus()
            verify(!inView.activeFocus)
            verify(inView.focus) // kept inside the view's scope
        }

        function test_highlighted_starts_set_then_follows_when_reset() {
            compare(area.highlighted, true)
            compare(view.highlighted, false)
            view.highlighted = undefined
            compare(view.highlighted, true)
            area.highlighted = false
            compare(view.highlighted, false)
            view.highlighted = false
            area.highlighted = true
        }

        function test_passes_highlight_down() {
            view.highlighted = true
            compare(label.highlighted, true)
            view.highlighted = false
            compare(label.highlighted, false)
        }

        function test_slideable_api_still_there() {
            compare(view.cacheSize, 3)
            compare(view.cacheExpiry, 0)
            compare(view.currentItem, null)
        }
    }
}
