// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ClockItem's hour mode follows the phone's 24-hour clock setting (dconf
// /sailfish/i18n/lc_timeformat24h) while it is open: 24 hours when it is
// "24", 12 hours otherwise. The settings store is a file of the test's own
// (KEEL_DCONF_FILE, set in CMakeLists.txt).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0
import Nemo.Configuration 1.0

Item {
    id: root
    width: 540
    height: 960

    ConfigurationValue {
        id: setting
        key: "/sailfish/i18n/lc_timeformat24h"
    }

    ClockItem { id: clock; time: new Date(2026, 9, 8, 18, 5, 0) }

    TestCase {
        name: "ClosedClockSetting"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
        }

        function test_follows_the_setting() {
            setting.value = undefined
            tryCompare(clock, "hourMode", DateTime.TwelveHours)
            setting.value = "24"
            tryCompare(clock, "hourMode", DateTime.TwentyFourHours)
            setting.value = "12"
            tryCompare(clock, "hourMode", DateTime.TwelveHours)
            setting.value = "other"
            compare(clock.hourMode, DateTime.TwelveHours)
            // Written: the link ends.
            clock.hourMode = DateTime.TwentyFourHours
            setting.value = "12"
            wait(50)
            compare(clock.hourMode, DateTime.TwentyFourHours)
        }
    }
}
