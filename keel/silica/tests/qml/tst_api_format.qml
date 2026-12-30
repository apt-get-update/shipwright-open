// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Format and Formatter as in Silica 1.2: every date type with its number,
// which form each one takes by the date's distance, formatDuration with one
// argument, and where formatFileSize changes its unit. The layouts in other
// languages are in tests/timeformat.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 540
    height: 960

    TestCase {
        name: "ApiFormat"

        // 14 October 2026 (a Wednesday), noon.
        property var now: new Date(2026, 9, 14, 12, 0, 0)

        function init() {
            failOnWarning(/.?/)
            Format._setReferenceTime(now)
        }

        function cleanup() { Format._setReferenceTime(new Date(NaN)) }

        function daysAgo(n) { return new Date(2026, 9, 14 - n, 9, 30, 0) }
        function minutesAgo(n) { return new Date(now.getTime() - n * 60000) }
        function decimal(value, digits) { return Number(value).toLocaleString(Qt.locale(), 'f', digits) }

        function test_numbers_data() {
            var names = ["Timepoint", "TimepointRelative", "TimepointRelativeCurrentDay",
                         "TimepointRelativeCurrentDayDetailed", "TimepointSectionRelative",
                         "TimepointSectionHistorical", "WeekdayNameStandalone", "DurationElapsed",
                         "DurationElapsedShort", "TimeElapsed", "TimeElapsedShort", "TimeValueTwelveHours",
                         "TimeValueTwentyFourHours", "TimeValue", "DateFull", "DateLong", "MonthNameStandalone",
                         "MonthNameStandaloneShort", "DateMedium", "DateMediumWithoutYear", "DateFullWithoutYear"]
            var rows = []
            for (var i = 0; i < names.length; ++i)
                rows.push({ tag: names[i], value: i })
            rows.push({ tag: "DurationAuto", value: 0 })
            rows.push({ tag: "DurationShort", value: 1 })
            rows.push({ tag: "DurationLong", value: 2 })
            return rows
        }

        function test_numbers(data) {
            verify(Formatter[data.tag] !== undefined)
            compare(Formatter[data.tag], data.value)
            verify(Format[data.tag] !== undefined)
            compare(Format[data.tag], data.value)
        }

        function test_sectionRelative() {
            var type = Formatter.TimepointSectionRelative
            compare(Format.formatDate(daysAgo(0), type), "")
            compare(Format.formatDate(daysAgo(1), type), "Yesterday")
            // Thursday the 8th, six days back.
            var weekday = Qt.locale().standaloneDayName(4, Locale.LongFormat)
            compare(Format.formatDate(daysAgo(6), type).toLowerCase(), weekday.toLowerCase())
            var week = Format.formatDate(daysAgo(7), type)
            compare(week.toLowerCase(), Format.formatDate(daysAgo(7), Formatter.DateFullWithoutYear).toLowerCase())
            verify(week.indexOf("2026") < 0, week)
            verify(Format.formatDate(daysAgo(364), type).indexOf("2025") < 0)
            compare(Format.formatDate(daysAgo(365), type).toLowerCase(),
                    Format.formatDate(daysAgo(365), Formatter.DateFull).toLowerCase())
            verify(Format.formatDate(daysAgo(365), type).indexOf("2025") >= 0)
            compare(week.charAt(0), week.charAt(0).toUpperCase())
        }

        function test_sectionHistorical() {
            var type = Formatter.TimepointSectionHistorical
            verify(type !== undefined)
            compare(Format.formatDate(daysAgo(0), type), "")
            compare(Format.formatDate(daysAgo(1), type), "Yesterday")
            compare(Format.formatDate(daysAgo(6), type).toLowerCase(),
                    Qt.locale().standaloneDayName(4, Locale.LongFormat).toLowerCase())
            var month = Format.formatDate(daysAgo(60), type) // in August
            compare(month.toLowerCase(), Qt.locale().standaloneMonthName(7, Locale.LongFormat).toLowerCase())
            compare(month.charAt(0), month.charAt(0).toUpperCase())
            compare(Format.formatDate(daysAgo(364), type).toLowerCase(),
                    Qt.locale().standaloneMonthName(9, Locale.LongFormat).toLowerCase())
            compare(Format.formatDate(daysAgo(365), type), "2025")
        }

        function test_relative() {
            var type = Formatter.TimepointRelative
            compare(Format.formatDate(daysAgo(0), type), Format.formatDate(daysAgo(0), Formatter.TimeValue))
            compare(Format.formatDate(daysAgo(1), type), "Yesterday")
            compare(Format.formatDate(daysAgo(6), type), Qt.locale().standaloneDayName(4, Locale.LongFormat))
            compare(Format.formatDate(daysAgo(7), type),
                    Format.formatDate(daysAgo(7), Formatter.DateMediumWithoutYear))
            verify(Format.formatDate(daysAgo(364), type).indexOf("2025") < 0)
            compare(Format.formatDate(daysAgo(365), type), Format.formatDate(daysAgo(365), Formatter.DateMedium))
            verify(Format.formatDate(daysAgo(365), type).indexOf("2025") >= 0)
        }

        function test_elapsed_data() {
            return [
                { tag: "59 seconds", minutes: 59 / 60, text: "now", brief: "now" },
                { tag: "59 seconds ahead", minutes: -59 / 60, text: "now", brief: "now" },
                { tag: "1 minute", minutes: 1, text: "1 minute ago", brief: "1 min" },
                { tag: "59 minutes", minutes: 59.9, text: "59 minutes ago", brief: "59 min" },
                { tag: "1 hour", minutes: 60, text: "1 hour ago", brief: "1 h" },
                { tag: "23 hours", minutes: 24 * 60 - 1, text: "23 hours ago", brief: "23 h" },
                { tag: "1 day", minutes: 24 * 60, text: "1 day ago", brief: "1 d" },
                { tag: "27 days", minutes: 28 * 24 * 60 - 1, text: "27 days ago", brief: "27 d" },
                { tag: "28 days", minutes: 28 * 24 * 60, text: "1 month ago", brief: "1 mo" },
                { tag: "5 minutes ahead", minutes: -5, text: "in 5 minutes", brief: "in 5 min" },
                { tag: "3 days ahead", minutes: -3 * 24 * 60, text: "in 3 days", brief: "in 3 d" }
            ]
        }

        function test_elapsed(data) {
            var date = minutesAgo(data.minutes)
            compare(Format.formatDate(date, Formatter.DurationElapsed), data.text)
            compare(Format.formatDate(date, Formatter.TimeElapsed), data.text)
            compare(Format.formatDate(date, Formatter.DurationElapsedShort), data.brief)
            compare(Format.formatDate(date, Formatter.TimeElapsedShort), data.brief)
        }

        function test_elapsedMonths() {
            compare(Format.formatDate(new Date(2026, 4, 14, 12, 0, 0), Formatter.DurationElapsed), "5 months ago")
            compare(Format.formatDate(new Date(2026, 4, 15, 12, 0, 0), Formatter.DurationElapsed), "4 months ago")
        }

        function test_unknownType() {
            ignoreWarning(/unknown format type 21/)
            compare(Format.formatDate(now, 21), "")
        }

        function test_deprecated() {
            ignoreWarning(/TimepointRelativeCurrentDay is deprecated/)
            compare(Format.formatDate(daysAgo(0), Formatter.TimepointRelativeCurrentDay),
                    Format.formatDate(daysAgo(0), Formatter.TimeValue))
            ignoreWarning(/TimepointRelativeCurrentDayDetailed is deprecated/)
            compare(Format.formatDate(daysAgo(0), Formatter.TimepointRelativeCurrentDayDetailed),
                    Format.formatDate(daysAgo(0), Formatter.TimeValue))
        }

        function test_duration_data() {
            return [
                { tag: "zero", seconds: 0, automatic: "0:00", brief: "0:00", full: "0:00:00" },
                { tag: "75", seconds: 75, automatic: "1:15", brief: "1:15", full: "0:01:15" },
                { tag: "3599", seconds: 3599, automatic: "59:59", brief: "59:59", full: "0:59:59" },
                { tag: "3600", seconds: 3600, automatic: "1:00:00", brief: "0:00", full: "1:00:00" },
                { tag: "3700", seconds: 3700, automatic: "1:01:40", brief: "1:40", full: "1:01:40" },
                { tag: "ten hours", seconds: 36000, automatic: "10:00:00", brief: "0:00", full: "10:00:00" }
            ]
        }

        function test_duration(data) {
            compare(Format.formatDuration(data.seconds, Formatter.DurationShort), data.brief)
            compare(Format.formatDuration(data.seconds, Formatter.DurationLong), data.full)
            compare(Format.formatDuration(data.seconds, Formatter.DurationAuto), data.automatic)
            // What QML compiled against an older Keel passes for its
            // DurationShort and DurationLong.
            compare(Format.formatDuration(data.seconds, -1), data.automatic)
            compare(Format.formatDuration(data.seconds), data.automatic)
        }

        function test_fileSize_data() {
            var kB = 1024, MB = 1024 * kB, GB = 1024 * MB, TB = 1024 * GB
            return [
                { tag: "99 bytes", bytes: 99, unit: 0, number: 99, digits: 0 },
                { tag: "100 bytes", bytes: 100, unit: 1, number: 0.1, digits: 1 },
                { tag: "500 bytes", bytes: 500, unit: 1, number: 0.5, digits: 1 },
                { tag: "99.9 kB", bytes: Math.round(99.9 * kB), unit: 1, number: 99.9, digits: 1 },
                { tag: "100 kB", bytes: 100 * kB, unit: 2, number: 0.1, digits: 1 },
                { tag: "117.7 MB", bytes: 123456789, unit: 2, number: 117.7, digits: 1 },
                { tag: "999.9 MB", bytes: Math.round(999.9 * MB), unit: 2, number: 999.9, digits: 1 },
                { tag: "1000 MB", bytes: 1000 * MB, unit: 3, number: 1.0, digits: 1 },
                { tag: "1000 GB", bytes: 1000 * GB, unit: 4, number: 1.0, digits: 1 },
                { tag: "2000 TB", bytes: 2000 * TB, unit: 4, number: 2000, digits: 1 }
            ]
        }

        // The unit's symbol is the language's: of a size sure to have it.
        function unit(n) {
            var text = Format.formatFileSize([1, 1024, 1024 * 1024, Math.pow(1024, 3), Math.pow(1024, 4)][n])
            return text.substring(text.indexOf(" "))
        }

        function test_fileSize(data) {
            compare(Format.formatFileSize(data.bytes), decimal(data.number, data.digits) + unit(data.unit))
        }

        function test_fileSizePrecision() {
            compare(Format.formatFileSize(123456789, 2), decimal(117.74, 2) + unit(2))
            compare(Format.formatFileSize(123456789, 0), decimal(118, 0) + unit(2))
        }
    }
}
