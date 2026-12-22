// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// HighlightImageBase (qml/private/HighlightImageBase.qml) against the API
// reference (design/silica-spec/0-api-reference.adoc, Silica::HighlightImageBase)
// and 3-look.adoc: Silica's 9 properties (palette, highlighted, color,
// highlightColor, colorWeight, monochromeWeight, fillMode,
// horizontalAlignment, verticalAlignment) with their change signals. The
// native colorWeight/monochromeWeight blend is an open spec question: only
// the API is checked here.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 200
    height: 200

    Private.HighlightImageBase {
        id: image
        width: 32
        height: 32
    }

    SignalSpy {
        id: colorWeightSpy
        target: image
        signalName: "colorWeightChanged"
    }

    SignalSpy {
        id: monochromeWeightSpy
        target: image
        signalName: "monochromeWeightChanged"
    }

    TestCase {
        name: "HighlightImageBase"
        when: windowShown

        function test_properties() {
            var names = ["palette", "highlighted", "color", "highlightColor", "colorWeight",
                         "monochromeWeight", "fillMode", "horizontalAlignment", "verticalAlignment"]
            for (var i = 0; i < names.length; ++i)
                verify(names[i] in image, "property " + names[i])
            verify(image.palette !== null && image.palette !== undefined, "palette")
        }

        function test_colorWeight() {
            compare(typeof image.colorWeight, "number")
            colorWeightSpy.clear()
            var start = image.colorWeight
            image.colorWeight = 0.25
            compare(image.colorWeight, 0.25)
            image.colorWeight = 0.25
            compare(colorWeightSpy.count, start === 0.25 ? 0 : 1, "one change, equal value ignored")
            image.colorWeight = start
        }

        function test_monochromeWeight() {
            compare(image.monochromeWeight, 1.0)
            monochromeWeightSpy.clear()
            image.monochromeWeight = 0.5
            image.monochromeWeight = 0.5
            compare(monochromeWeightSpy.count, 1)
            image.monochromeWeight = 1.0
        }
    }
}
