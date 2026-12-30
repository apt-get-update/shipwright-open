// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ClockItem (private): the time in the middle of TimePickerDialog, with a
// small, dim AM or PM beside it on a 12-hour clock. Silica's own file is not
// open (no BSD header in sailfishsilica-qt5 1.2.156); Keel's own
// implementation. `hourMode` follows the phone's 24-hour clock setting (dconf)
// until it is written: 24 hours when that is "24", else 12.
import QtQuick
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0

Row {
    id: root

    property date time
    property int hourMode: timeFormat.value === "24" ? DateTime.TwentyFourHours : DateTime.TwelveHours
    // Not empty: this language writes AM and PM before the time.
    property string startWithAp: qsTrId("components-la-time_start_with_ap")

    readonly property bool _twentyFourHours: hourMode === DateTime.TwentyFourHours
    readonly property bool _apFirst: startWithAp !== "" && startWithAp !== "components-la-time_start_with_ap"

    // `text`, or `english` when it is the id itself: no catalogue has it.
    function _translated(text, id, english) {
        return text === id ? english : text
    }

    // The first `field` twice ("hh") in `pattern` becomes `value` with a
    // leading zero, else the first one ("h") becomes `value` without, in the
    // locale's digits.
    function _fill(pattern, field, value) {
        var digits = value.toLocaleString(Qt.locale(), "f", 0)
        if (pattern.indexOf(field + field) >= 0) {
            var zero = value < 10 ? (0).toLocaleString(Qt.locale(), "f", 0) : ""
            return pattern.replace(field + field, zero + digits)
        }
        return pattern.replace(field, digits)
    }

    function _twelveHourTime(date) {
        if (isNaN(date.getTime()))
            return ""
        //% "h:mm"
        var pattern = _translated(qsTrId("components-la-12h_time_pattern_without_ap"),
                                  "components-la-12h_time_pattern_without_ap", "h:mm")
        return _fill(_fill(pattern, "h", date.getHours() % 12 || 12), "m", date.getMinutes())
    }

    layoutDirection: _apFirst ? Qt.RightToLeft : Qt.LeftToRight

    ConfigurationValue {
        id: timeFormat
        key: "/sailfish/i18n/lc_timeformat24h"
    }

    Label {
        id: timeLabel

        font {
            pixelSize: Theme.fontSizeHuge
            family: Theme.fontFamilyHeading
        }
        text: root._twentyFourHours ? Format.formatDate(root.time, Formatter.TimeValueTwentyFourHours)
                                    : root._twelveHourTime(root.time)
    }

    Label {
        anchors.baseline: timeLabel.baseline
        visible: !root._twentyFourHours
        opacity: Theme.opacityLow
        font {
            pixelSize: timeLabel.font.pixelSize / 2.5
            family: Theme.fontFamily
            bold: true
        }
        text: root.time.getHours() < 12
              //% "AM"
              ? root._translated(qsTrId("jolla-clock-la-am"), "jolla-clock-la-am", "AM")
              //% "PM"
              : root._translated(qsTrId("jolla-clock-la-pm"), "jolla-clock-la-pm", "PM")
    }
}
