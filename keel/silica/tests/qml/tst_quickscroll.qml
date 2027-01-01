// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The quick scroll arrows (private/QuickScrollArea.qml on the C++
// QuickScrollButtonBase): a tap goes to the top or the bottom, also while the
// list still glides, and takes nothing else with it.
import QtQuick
import QtTest
import Sailfish.Silica
import Sailfish.Silica.private as Private

Item {
    id: root
    width: 1032
    height: 2272

    property int rowTaps

    SilicaListView {
        id: list
        anchors.fill: parent
        quickScroll: true
        model: 600
        delegate: ListItem {
            contentHeight: 120
            onClicked: root.rowTaps++
        }
    }

    // Rows under few headers first, then a header for nearly every row, as artists by their first letter
    // (the kanji last): the view's guess of its own length changes on the way down.
    SilicaListView {
        id: sections
        anchors.fill: parent
        visible: false
        model: ListModel { id: letters }
        section.property: "letter"
        section.delegate: SectionHeader { text: section }
        delegate: ListItem { contentHeight: 120 }
        footer: Item { width: 1; height: 200 }
    }

    // Its letter stands on the arrows in the middle of the list, and takes the press.
    Private.Scrollbar {
        id: scrollbar
        flickable: list
        text: "A"
        visible: false
    }

    // Docked over the end of the list, as a player bar.
    MouseArea {
        id: bar
        property int taps
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 160
        onClicked: taps++
    }

    SignalSpy { id: clicks; signalName: "clicked" }
    SignalSpy { id: presses; signalName: "pressedChanged" }

    TestCase {
        name: "QuickScroll"
        when: windowShown

        property Item area
        property Item upButton
        property Item downButton

        function findArea() {
            for (var i = 0; i < list.children.length; i++) {
                if (String(list.children[i]).indexOf("QuickScrollArea") === 0)
                    return list.children[i]
            }
            return null
        }

        function initTestCase() {
            tryVerify(findArea, 5000, "the list has its arrows")
            area = findArea()
            var buttons = []
            for (var i = 0; i < area.children[0].children.length; i++) {
                if (area.children[0].children[i].flickable === list)
                    buttons.push(area.children[0].children[i])
            }
            compare(buttons.length, 2)
            upButton = buttons[0]
            downButton = buttons[1]
        }

        // Thrown with a finger from the middle of the list; the arrows show.
        function throwList() {
            list.cancelFlick()
            tryCompare(area, "opacity", 0)
            list.contentY = 30000
            var touch = touchEvent(list)
            touch.press(1, list, 300, 2000).commit()
            for (var i = 1; i <= 8; i++) {
                wait(10)
                touch.move(1, list, 300, 2000 - i * 200).commit()
            }
            touch.release(1, list, 300, 400).commit()
            tryVerify(function() { return area.opacity > 0.9 })
            verify(list.flickingVertically, "the list glides")
            root.rowTaps = 0
        }

        function watch(button) {
            clicks.target = button
            clicks.clear()
            presses.target = button
            presses.clear()
        }

        function test_tap_data() {
            return [
                { tag: "up, gliding", up: true, rest: false },
                { tag: "down, gliding", up: false, rest: false },
                { tag: "up, at rest", up: true, rest: true },
                { tag: "down, at rest", up: false, rest: true }
            ]
        }

        function test_tap(data) {
            var button = data.up ? upButton : downButton
            throwList()
            if (data.rest)
                list.cancelFlick()
            watch(button)
            var touch = touchEvent(button)
            touch.press(1, button).commit()
            verify(button.pressed)
            verify(!(data.up ? downButton : upButton).pressed)
            wait(60)
            verify(button.pressed, "still pressed once the list has stopped")
            verify(!list.flickingVertically)
            touch.release(1, button).commit()
            verify(!button.pressed)
            compare(clicks.count, 1)
            compare(presses.count, 2)
            tryVerify(function() { return data.up ? list.atYBeginning : list.atYEnd })
            tryCompare(list, "opacity", 1)
            wait(300)
            verify(data.up ? list.atYBeginning : list.atYEnd, "and stays there")
            compare(root.rowTaps, 0)
        }

        function test_sections_data() {
            return [{ tag: "from the top", from: 0 }, { tag: "from the middle", from: 0.5 }, { tag: "from near the end", from: 0.97 }]
        }

        function test_sections(data) {
            if (!letters.count) {
                for (var i = 0; i < 900; i++)
                    letters.append({ letter: i < 600 ? "a" + Math.floor(i / 40) : "k" + i })
            }
            sections.visible = true
            sections.positionViewAtBeginning()
            wait(50)
            sections.contentY = sections.originY + data.from * (sections.contentHeight - sections.height)
            wait(50)
            sections.scrollToBottom()
            tryVerify(function() { return sections.atYEnd && sections.opacity === 1 }, 3000)
            wait(500)
            verify(sections.atYEnd, "and stays there")
            compare(sections.indexAt(10, sections.contentY + sections.height - 210), 899)
            sections.scrollToTop()
            tryVerify(function() { return sections.atYBeginning && sections.opacity === 1 }, 3000)
            wait(500)
            compare(sections.indexAt(10, sections.contentY + 100), 0)
            sections.visible = false
        }

        function test_underTheLetter() {
            scrollbar.visible = true
            throwList()
            watch(downButton)
            list.cancelFlick()
            var at = scrollbar.mapToItem(root, scrollbar.width / 2, scrollbar.height / 2)
            list.contentY += (root.height / 2 + 110 - at.y) * (list.contentHeight / list.height)
            wait(30)
            at = scrollbar.mapToItem(root, scrollbar.width / 2, scrollbar.height / 2)
            verify(downButton.contains(root.mapToItem(downButton, at.x, at.y)), "the letter is on the arrow")
            var touch = touchEvent(root)
            touch.press(1, root, at.x, at.y).commit()
            verify(scrollbar.highlighted, "the letter takes the press")
            touch.release(1, root, at.x, at.y).commit()
            compare(clicks.count, 1)
            tryVerify(function() { return list.atYEnd })
            scrollbar.visible = false
        }

        function test_mouse() {
            throwList()
            watch(upButton)
            mousePress(upButton)
            verify(upButton.pressed)
            mouseRelease(upButton)
            compare(clicks.count, 1)
            tryVerify(function() { return list.atYBeginning })
            compare(root.rowTaps, 0)
        }

        // A drag that starts on an arrow scrolls the list, as anywhere else.
        function test_drag() {
            throwList()
            watch(downButton)
            var touch = touchEvent(downButton)
            touch.press(1, downButton, 50, 400).commit()
            verify(downButton.pressed)
            var y = list.contentY
            for (var i = 1; i <= 10; i++) {
                wait(10)
                touch.move(1, downButton, 50, 400 - i * 20).commit()
            }
            verify(!downButton.pressed)
            verify(list.contentY > y, "the list follows the finger")
            touch.move(1, downButton, 50, 400).commit()
            verify(!downButton.pressed, "coming back does not press again")
            touch.release(1, downButton, 50, 400).commit()
            compare(clicks.count, 0)
        }

        function test_releaseBesideIt() {
            throwList()
            watch(upButton)
            var touch = touchEvent(upButton)
            touch.press(1, upButton, 10, 400).commit()
            touch.move(1, upButton, -200, 400).commit()
            verify(upButton.pressed, "sideways there is no limit")
            touch.release(1, upButton, -200, 400).commit()
            verify(!upButton.pressed)
            compare(clicks.count, 0)
        }

        function test_coveredByABar() {
            throwList()
            watch(downButton)
            bar.taps = 0
            var touch = touchEvent(root)
            touch.press(1, root, root.width - 50, root.height - 50).commit()
            touch.release(1, root, root.width - 50, root.height - 50).commit()
            compare(bar.taps, 1)
            compare(clicks.count, 0)
            tryVerify(function() { return !list.moving }, 10000)
            verify(!list.atYEnd)
        }

        function test_hiddenArrows() {
            list.cancelFlick()
            tryCompare(area, "opacity", 0)
            list.contentY = 30000
            watch(upButton)
            root.rowTaps = 0
            mouseClick(list, upButton.width ? list.width - 50 : 0, 600)
            compare(clicks.count, 0)
            tryCompare(root, "rowTaps", 1)
            compare(list.contentY, 30000)
        }
    }
}
