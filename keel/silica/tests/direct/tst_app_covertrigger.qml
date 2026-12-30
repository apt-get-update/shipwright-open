// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Direct mode: a tap Lipstick reports on a cover action fires the action at
// that index of the enabled list, only on a cover that is in a window.
import QtQuick
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960
    property var log: []

    Cover {
        id: cover
        CoverActionList {
            id: idle
            enabled: false
            CoverAction { onTriggered: root.log.push("idle") }
        }
        CoverActionList {
            CoverAction { onTriggered: root.log.push("first") }
            CoverAction { onTriggered: root.log.push("second") }
        }
    }

    TestCase {
        name: "AppCoverTrigger"
        when: windowShown

        function init() {
            root.log = []
        }

        function test_1_trigger() {
            Shell.coverActionTriggered(1)
            Shell.coverActionTriggered(0)
            Shell.coverActionTriggered(2)
            compare(root.log, ["second", "first"])
        }

        function test_2_enabledList() {
            idle.enabled = true
            Shell.coverActionTriggered(0)
            compare(root.log, ["idle"])
            idle.enabled = false
        }

        function test_3_outOfItsWindow() {
            cover.parent = null
            Shell.coverActionTriggered(0)
            compare(root.log, [])
            cover.parent = root
            Shell.coverActionTriggered(0)
            compare(root.log, ["first"])
        }
    }
}
