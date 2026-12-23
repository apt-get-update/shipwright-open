// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperWindow (Sailfish.Silica.private), against
// design/silica-spec/6-background-gpu.adoc section 9 (B15 answer) and
// 0-api-reference.adoc: a Qt Quick window; windowVisible, parentWindow
// (the transient parent), windowWidth / windowHeight (the geometry; writes
// <= 0 ignored) with their change signals; shown iff windowVisible and the
// parent exists and is visible, re-evaluated through one posted event.
import QtQuick
import QtQuick.Window
import QtTest
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 100
    height: 100

    Window {
        id: hiddenParent
        width: 50
        height: 50
        visible: false
    }

    Component {
        id: windowComponent
        Private.WallpaperWindow {
            windowWidth: 40
            windowHeight: 30.4
            Rectangle {
                objectName: "fill"
                anchors.fill: parent
                color: "#ff0000"
            }
        }
    }

    SignalSpy { id: visibleSpy; signalName: "windowVisibleChanged" }
    SignalSpy { id: parentSpy; signalName: "parentWindowChanged" }
    SignalSpy { id: widthSpy; signalName: "windowWidthChanged" }
    SignalSpy { id: heightSpy; signalName: "windowHeightChanged" }
    SignalSpy { id: shownSpy; signalName: "visibleChanged" }

    TestCase {
        id: test
        name: "WallpaperWindow"
        when: windowShown

        function test_api_and_defaults() {
            var w = createTemporaryObject(windowComponent, root)
            verify(w)
            // A Qt Quick window (QWindow API, content item).
            verify(w.contentItem)
            compare(typeof w.raise, "function")
            compare(typeof w.lower, "function")
            compare(w.windowVisible, false)
            compare(w.visible, false)
            compare(w.parentWindow, null)
            // The geometry: whole pixels.
            compare(w.width, 40)
            compare(w.height, 30)
            compare(w.windowWidth, 40)
            compare(w.windowHeight, 30)
            compare(w.contentItem.children.length, 1)
            compare(w.contentItem.children[0].objectName, "fill")
        }

        function test_shown_only_with_a_visible_parent() {
            var w = createTemporaryObject(windowComponent, root)
            visibleSpy.target = w; visibleSpy.clear()
            parentSpy.target = w; parentSpy.clear()

            w.windowVisible = true
            compare(visibleSpy.count, 1)
            wait(50)
            verify(!w.visible, "no parent: hidden")

            w.parentWindow = hiddenParent
            compare(parentSpy.count, 1)
            compare(w.transientParent, hiddenParent)
            wait(50)
            verify(!w.visible, "hidden parent: hidden")

            hiddenParent.visible = true
            tryVerify(function() { return w.visible }, 1000, "parent shown: shown")
            hiddenParent.visible = false
            tryVerify(function() { return !w.visible }, 1000, "parent hidden again: hidden")

            w.parentWindow = root.Window.window
            compare(w.transientParent, root.Window.window)
            tryVerify(function() { return w.visible })
            w.raise()
            w.lower()

            w.windowVisible = false
            compare(visibleSpy.count, 2)
            tryVerify(function() { return !w.visible })

            w.windowVisible = true
            tryVerify(function() { return w.visible })
            w.parentWindow = null
            compare(w.transientParent, null)
            compare(parentSpy.count, 3)
            tryVerify(function() { return !w.visible })
        }

        function test_size() {
            var w = createTemporaryObject(windowComponent, root)
            widthSpy.target = w; widthSpy.clear()
            heightSpy.target = w; heightSpy.clear()
            w.windowWidth = 64
            w.windowHeight = 48
            compare(w.width, 64)
            compare(w.height, 48)
            compare(w.windowWidth, 64)
            compare(widthSpy.count, 1)
            compare(heightSpy.count, 1)
            // Writes <= 0 are ignored.
            w.windowWidth = 0
            w.windowHeight = -5
            compare(w.windowWidth, 64)
            compare(w.windowHeight, 48)
            compare(widthSpy.count, 1)
            compare(heightSpy.count, 1)
        }

        function test_changes_coalesce() {
            var w = createTemporaryObject(windowComponent, root, { "parentWindow": root.Window.window })
            shownSpy.target = w; shownSpy.clear()
            // Shown and hidden again before the posted event: never shown.
            w.windowVisible = true
            w.windowVisible = false
            wait(50)
            compare(shownSpy.count, 0)
            verify(!w.visible)
        }
    }
}
