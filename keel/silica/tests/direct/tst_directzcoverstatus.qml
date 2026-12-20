// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Direct mode: Cover.status follows Lipstick's coverstatus D-Bus signal
// (session bus, /com/jolla/lipstick, com.jolla.lipstick; one int 0..3,
// delivered to Shell.setLipstickCoverStatus) once one has come; until then
// it follows the cover window's visibility (plugin/cpp/shellclient.cpp,
// Cover.qml). Runs last in this directory: Shell is process-wide.
import QtQuick
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "DirectZCoverStatus"
    when: windowShown
    width: 200
    height: 300

    Cover { id: cover }

    function test_1_fallback_before_any_signal() {
        // No cover window shown here: the visibility fallback says Inactive.
        compare(Shell.lipstickCoverStatus, -1)
        compare(cover.status, Cover.Inactive)
    }

    function test_2_four_states() {
        Shell.setLipstickCoverStatus(1)
        compare(Shell.lipstickCoverStatus, 1)
        compare(cover.status, Cover.Activating)
        Shell.setLipstickCoverStatus(2)
        compare(cover.status, Cover.Active)
        Shell.setLipstickCoverStatus(3)
        compare(cover.status, Cover.Deactivating)
        Shell.setLipstickCoverStatus(0)
        compare(cover.status, Cover.Inactive)
    }

    function test_3_invalid_status_ignored() {
        Shell.setLipstickCoverStatus(2)
        ignoreWarning(/invalid status: 4/)
        Shell.setLipstickCoverStatus(4)
        compare(Shell.lipstickCoverStatus, 2)
        compare(cover.status, Cover.Active)
        ignoreWarning(/invalid status: -1/)
        Shell.setLipstickCoverStatus(-1)
        compare(cover.status, Cover.Active)
        Shell.setLipstickCoverStatus(0)
    }
}
