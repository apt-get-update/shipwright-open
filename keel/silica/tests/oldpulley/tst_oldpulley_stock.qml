// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The menus' look follows the phone's: Silica 1.1's (a line of light, a soft
// band on the item, no bar at rest) under the Patchmanager patch "Return old
// pulley menu", else the stock one. `old` says which this run expects;
// KEEL_PATCHMANAGER_DIR (CMakeLists.txt) is the phone's side.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960
    property var log: []

    Rectangle { anchors.fill: parent; color: "black" }
    SilicaFlickable {
        id: flick
        anchors.fill: parent
        contentHeight: 1500
        PullDownMenu {
            id: pull
            MenuItem { id: first; text: "First" }
            MenuItem { id: last; text: "Last"; onEarlyClick: root.log.push("early"); onClicked: root.log.push("clicked") }
        }
        PushUpMenu {
            id: push
            MenuItem { text: "More" }
        }
    }
    HighlightBar { id: bar }

    TestCase {
        name: "OldPulley"
        when: windowShown
        readonly property bool old: false

        function init() { failOnWarning(/.?/) }

        function glow(item) { // the GlassItem in a menu, or null
            for (var i = 0; i < item.children.length; ++i) {
                var child = item.children[i]
                if (child.falloffRadius !== undefined)
                    return child
                var found = glow(child)
                if (found)
                    return found
            }
            return null
        }
        function band(menu) { // the menu's HighlightBar
            for (var i = 0; i < menu.children.length; ++i)
                if (menu.children[i].opacityAnimationDuration !== undefined)
                    return menu.children[i]
            return null
        }

        function test_follows_the_phone() {
            compare(Private.Config._keelOldPulley, old)
            compare(glow(pull) !== null, old)
            compare(glow(push) !== null, old)
            compare(bar.height, old ? Math.round(Theme.itemSizeExtraSmall / 2) : Theme.itemSizeExtraSmall)
            compare(band(pull).opacity, old ? 0 : 1) // the stock bar shows at rest
            compare(band(push).opacity, old ? 0 : 1)
        }

        function test_glow_on_the_edge() {
            if (!old)
                return
            var g = glow(pull)
            compare(g.width, pull.width)
            compare(g.height, 2 * Theme.paddingLarge)
            compare(g.mapToItem(pull, 0, g.height / 2).y, pull.height)
            g = glow(push)
            compare(g.mapToItem(push, 0, g.height / 2).y, -1)
        }

        function test_busy_pulses() {
            if (!old)
                return
            var g = glow(pull)
            pull.busy = true
            tryVerify(function() { return g.brightness < 0.5 }, 2000)
            pull.busy = false
            tryCompare(g, "brightness", 1.0)
            tryCompare(g, "falloffRadius", 0.2)
        }

        function test_select() { // pull to the last item: lit; let go: clicked once, the early click first
            root.log = []
            var y = 100
            mousePress(flick, 270, y)
            for (var i = 0; i < 400 && pull.menuItem !== last; ++i)
                mouseMove(flick, 270, y += 2, 5)
            compare(pull.menuItem, last)
            tryCompare(band(pull), "opacity", old ? 0.3 : Theme.highlightBackgroundOpacity)
            if (old)
                verify(Qt.colorEqual(band(pull).color, pull.palette.highlightColor))
            mouseRelease(flick, 270, y)
            tryCompare(root, "log", ["early", "clicked"])
            tryCompare(pull, "active", false)
            tryCompare(flick, "contentY", flick.originY)
        }
    }
}
