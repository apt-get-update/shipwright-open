// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ClockItem (private), the time in the middle of TimePickerDialog: primary
// colour, and a small, dim, bold AM or PM beside it on a 12-hour clock.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 540
    height: 960

    function at(hour, minute) { return new Date(2026, 9, 8, hour, minute, 0) }

    ClockItem { id: clock }

    Component { id: dialog; TimePickerDialog { hour: 13; minute: 30 } }

    TestCase {
        name: "ClosedClockItem"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
        }

        // The Labels of the clock that show, from left to right.
        function texts() {
            var found = []
            for (var i = 0; i < clock.children.length; ++i) {
                var child = clock.children[i]
                if (child.text !== undefined && child.visible)
                    found.push(child)
            }
            found.sort(function(a, b) { return a.x - b.x })
            return found
        }

        function test_look() {
            clock.hourMode = DateTime.TwelveHours
            clock.time = root.at(18, 5)
            tryVerify(function() { return texts().length === 2 && texts()[1].x > 0 })
            var time = texts()[0]
            var mark = texts()[1]
            compare(time.text, "6:05")
            compare(mark.text, "PM")
            compare(time.color, Theme.primaryColor)
            compare(mark.color, Theme.primaryColor)
            compare(time.opacity, 1)
            compare(mark.opacity, Theme.opacityLow)
            compare(time.font.pixelSize, Theme.fontSizeHuge)
            compare(mark.font.pixelSize, Math.round(Theme.fontSizeHuge / 2.5))
            compare(time.font.family, Theme.fontFamilyHeading)
            verify(!time.font.bold)
            verify(mark.font.bold)
            compare(mark.y + mark.baselineOffset, time.y + time.baselineOffset)
            compare(mark.x, time.x + time.width)
        }

        function test_time_data() {
            return [
                { tag: "midnight", hour: 0, minute: 7, twelve: "12:07", mark: "AM", twentyFour: "00:07" },
                { tag: "morning", hour: 9, minute: 30, twelve: "9:30", mark: "AM", twentyFour: "09:30" },
                { tag: "noon", hour: 12, minute: 0, twelve: "12:00", mark: "PM", twentyFour: "12:00" },
                { tag: "evening", hour: 23, minute: 59, twelve: "11:59", mark: "PM", twentyFour: "23:59" }
            ]
        }

        function test_time(data) {
            clock.time = root.at(data.hour, data.minute)
            clock.hourMode = DateTime.TwelveHours
            compare(texts().length, 2)
            tryVerify(function() { return texts()[0].x < texts()[1].x })
            compare(texts()[0].text, data.twelve)
            compare(texts()[1].text, data.mark)
            clock.hourMode = DateTime.TwentyFourHours
            compare(texts().length, 1)
            compare(texts()[0].text, data.twentyFour)
        }

        function test_mark_first() {
            clock.time = root.at(9, 30)
            clock.hourMode = DateTime.TwelveHours
            clock.startWithAp = "yes"
            tryVerify(function() { return texts()[0].text === "AM" })
            compare(texts()[1].text, "9:30")
            clock.startWithAp = ""
            tryVerify(function() { return texts()[1].text === "AM" })
        }

        // What an app reads: never DefaultHours.
        function test_dialog_hour_mode() {
            var d = dialog.createObject(root)
            verify(d)
            verify(d.hourMode === DateTime.TwelveHours || d.hourMode === DateTime.TwentyFourHours,
                   "hourMode " + d.hourMode)
            d.hourMode = DateTime.TwentyFourHours
            compare(d.hourMode, DateTime.TwentyFourHours)
            d.destroy()
        }
    }
}
