// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TimePickerGlassItem (private), the dots of TimePicker: placed by `value`,
// which moves at `velocity` steps a second and reads as the position on the
// way; colours by the palette's colour scheme; and TimePicker with it: the
// dot runs to the finger, then follows it.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 700
    height: 960

    Item {
        x: 300
        y: 300
        TimePickerGlassItem {
            id: dot
            anchors.centerIn: parent
        }
    }

    SilicaControl {
        id: lightPage
        palette.colorScheme: Theme.DarkOnLight
        TimePickerGlassItem { id: lightDot; highlighted: false }
    }
    SilicaControl {
        id: darkPage
        palette.colorScheme: Theme.LightOnDark
        TimePickerGlassItem { id: darkDot; highlighted: false }
    }

    TimePicker { id: picker }

    TestCase {
        name: "ClosedTimePickerDot"
        when: windowShown

        function init() {
            failOnWarning(/^(?!Member \S+ of the object \S+ overrides a member of the base object)/)
            dot.stepCount = 12
            dot.rotationRadius = 100
            jump(0)
        }

        function jump(value) {
            dot.animationEnabled = false
            dot.value = value
            dot.animationEnabled = true
        }

        // The dot's centre, from the centre of its track.
        function centre() { return dot.mapToItem(dot.parent, dot.width / 2, dot.height / 2) }

        function test_place_data() {
            return [
                { tag: "top", value: 0, x: 0, y: -100 },
                { tag: "right", value: 3, x: 100, y: 0 },
                { tag: "bottom", value: 6, x: 0, y: 100 },
                { tag: "left", value: -3, x: -100, y: 0 },
                { tag: "second turn", value: 15, x: 100, y: 0 }
            ]
        }

        function test_place(data) {
            compare(dot.width, Theme.itemSizeMedium)
            compare(dot.height, Theme.itemSizeMedium)
            jump(data.value)
            fuzzyCompare(centre().x, data.x, 1)
            fuzzyCompare(centre().y, data.y, 1)
            // Upright, wherever it is.
            compare(dot.rotation, 0)
        }

        function test_default_steps() {
            compare(lightDot.stepCount, 12)
            compare(lightDot.velocity, 30)
        }

        // Half the way takes about half the time; `value` is where the dot is.
        function test_constant_speed_data() {
            return [
                { tag: "6 steps at 30", steps: 6, velocity: 30, ms: 200 },
                { tag: "30 steps at 80", steps: 30, velocity: 80, ms: 375 },
                { tag: "30 steps at 30", steps: 30, velocity: 30, ms: 1000 }
            ]
        }

        function test_constant_speed(data) {
            dot.stepCount = 60
            dot.velocity = data.velocity
            var seen = []
            var record = function() { seen.push(dot.value) }
            dot.valueChanged.connect(record)
            var start = Date.now()
            dot.value = data.steps
            verify(dot.value < data.steps, "on its way")
            tryCompare(dot, "value", data.steps, 3000)
            var ms = Date.now() - start
            dot.valueChanged.disconnect(record)
            dot.velocity = 30
            verify(seen.length > 4)
            verify(ms > data.ms * 0.7 && ms < data.ms + 250, "took " + ms + " ms")
        }

        // The way `value` goes, not the shortest one.
        function test_direction() {
            dot.stepCount = 60
            jump(59)
            var seen = []
            var record = function() { seen.push(dot.value) }
            dot.valueChanged.connect(record)
            dot.value = 61
            tryCompare(dot, "value", 61)
            dot.valueChanged.disconnect(record)
            verify(seen.length > 0)
            for (var i = 0; i < seen.length; ++i)
                verify(seen[i] >= 59 && seen[i] <= 61, seen)
        }

        function test_moving_jumps() {
            dot.moving = true
            dot.value = 5
            compare(dot.value, 5)
            dot.moving = false
        }

        function test_look() {
            compare(darkDot.radius, 0.25)
            compare(darkDot.falloffRadius, 0.22)
            compare(darkDot.color, Theme.lightPrimaryColor)
            compare(darkDot.backgroundColor.a, 0)
            compare(lightDot.radius, 0.22)
            compare(lightDot.falloffRadius, 0.20)
            compare(lightDot.color, Theme.lightPrimaryColor)
            compare(lightDot.backgroundColor, lightPage.palette.highlightDimmerColor)
            darkDot.highlighted = true
            lightDot.highlighted = true
            compare(darkDot.color, darkPage.palette.highlightColor)
            compare(lightDot.color, lightPage.palette.highlightDimmerColor)
            darkDot.highlighted = false
            lightDot.highlighted = false
        }

        function dots() {
            var found = []
            for (var i = 0; i < picker.children.length; ++i) {
                if (picker.children[i].rotationRadius !== undefined)
                    found.push(picker.children[i])
            }
            return found
        }

        // A point on the hours' track at `hour`, 0 to 12.
        function hourPoint(hour) {
            var r = dots()[0].rotationRadius
            var a = 2 * Math.PI * hour / 12
            return Qt.point(picker.width / 2 + r * Math.sin(a), picker.height / 2 - r * Math.cos(a))
        }

        // Pressed at 6, then dragged on: the dot is still on its way at the
        // first move, and sticks to the finger once it is there.
        function test_picker_dot_runs_to_the_finger() {
            compare(dots().length, 2)
            var hours = dots()[0]
            picker.hour = 0
            compare(hours.value, 0)
            var p = hourPoint(5)
            mousePress(picker, p.x, p.y)
            compare(picker.hour, 5)
            verify(hours.value < 4, "the dot is on its way: " + hours.value)
            verify(!hours.moving)
            wait(120)
            tryCompare(hours, "value", 5)
            p = hourPoint(5.1)
            mouseMove(picker, p.x, p.y)
            tryCompare(hours, "moving", true)
            p = hourPoint(8)
            mouseMove(picker, p.x, p.y)
            tryCompare(picker, "hour", 8)
            compare(hours.value, 8)
            mouseRelease(picker, p.x, p.y)
            compare(picker.hour, 8)
        }

        // More than half a turn anticlockwise, the way from where the dot is to
        // the finger's hour does not always end on a whole number
        // (-14.000000000000002): the hour is right, and not one less.
        function test_picker_whole_hour() {
            var hours = dots()[0]
            var from = 0
            for (var i = 1; i < 5000 && !from; ++i) {
                var start = -14 + i / 1013
                if (start + (10 - start) % 12 - 12 < -14)
                    from = start
            }
            verify(from < 0)
            picker.hour = 0
            hours.value = from
            compare(hours.value, from)
            var p = hourPoint(10)
            mousePress(picker, p.x, p.y)
            compare(picker.hour, 10)
            mouseRelease(picker, p.x, p.y)
            tryCompare(hours, "value", -14)
        }

        // The hour is right wherever the dot is when the finger moves on.
        function test_picker_hour_while_the_dot_moves() {
            picker.hour = 0
            var p = hourPoint(1)
            mousePress(picker, p.x, p.y)
            for (var i = 1; i <= 40; ++i) {
                var hour = 1 + (i % 5)
                p = hourPoint(hour)
                mouseMove(picker, p.x, p.y, 7)
                tryCompare(picker, "hour", hour)
            }
            mouseRelease(picker, p.x, p.y)
        }
    }
}
