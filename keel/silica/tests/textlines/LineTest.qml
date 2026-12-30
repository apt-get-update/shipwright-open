// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Base of the line height tests: what Qt 5 made of the font's ascent and
// descent, each rounded up. The font is measured before anything here loads
// Keel, whose import changes what Qt says of it: each test file runs in a
// process of its own (tests/CMakeLists.txt), with a fontconfig file that
// turns hinting off, and makes its Silica items with silica().
import QtQuick
import QtTest

TestCase {
    id: testCase

    // Theme.fontFamily's default. Where it is not installed: the font Qt
    // takes in its place (a static one, linemetrics.h).
    readonly property string family: "Sail Sans Pro Light"
    readonly property var sizes: [30, 36, 42, 48, 60, 76, 96]
    property var ascents: ({})
    property var heights: ({})

    when: windowShown
    width: 1000
    height: 1000
    visible: true

    FontMetrics {
        id: metrics
        font.family: testCase.family
    }

    function measure() {
        var off = 0
        for (var i = 0; i < sizes.length; ++i) {
            metrics.font.pixelSize = sizes[i]
            verify(metrics.ascent > 0 && metrics.descent > 0, "the font has metrics")
            ascents[sizes[i]] = Math.ceil(metrics.ascent)
            heights[sizes[i]] = Math.ceil(metrics.ascent) + Math.ceil(metrics.descent)
            if (Math.ceil(metrics.ascent + metrics.descent) !== heights[sizes[i]])
                ++off
        }
        // Without this the tests would pass with Qt 6's own line heights.
        verify(off > 0, "the font's metrics are whole (hinting on, or Keel loaded before): nothing to test")
    }

    function sizeRows() {
        return sizes.map(function(s) { return { tag: s + " px", size: s } })
    }

    function silica(qml, properties) {
        var component = Qt.createComponent("data:text/plain," + encodeURIComponent(
            "import QtQuick\nimport Sailfish.Silica 1.0\n" + qml), Component.PreferSynchronous)
        compare(component.errorString(), "")
        var object = createTemporaryObject(component, testCase, properties)
        verify(object, "made")
        return object
    }
}
