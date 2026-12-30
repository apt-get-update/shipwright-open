// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Sailfish.Silica.Background's Material and filters: an app's file may declare
// its own property with one of their names, as in Silica, and Material's
// shaders and patternSize and ResizeFilter's size can be reset.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    id: root
    width: 64
    height: 64

    TestCase {
        name: "ApiBackground"

        function init() {
            // Qt 6.10+ warns that the app's property overrides one of the
            // base's; that is not an error.
            failOnWarning(/Final member|FINAL property|TypeError|ReferenceError|Unable to assign/)
        }

        function make(body) {
            var o = createTemporaryQmlObject("import QtQuick 2.6\nimport Sailfish.Silica.Background 1.0\n" + body, root)
            verify(o, body)
            return o
        }

        function test_declares_data() {
            var names = {
                "Material": ["vertexShader", "fragmentShader", "patternSize", "blending", "visible"],
                "ConvolutionFilter": ["enabled", "kernel"],
                "ResizeFilter": ["size", "fillMode", "maximumScaleFactor"],
                "SequenceFilter": ["filters"],
                "RepeatFilter": ["repetitions"],
                "ShaderFilter": ["vertexShader", "fragmentShader"]
            }
            var rows = []
            for (var type in names) {
                for (var i = 0; i < names[type].length; ++i)
                    rows.push({ tag: type + "." + names[type][i], type: type, name: names[type][i] })
            }
            return rows
        }

        function test_declares(data) {
            var o = make(data.type + " { property string " + data.name + ": 'app' }")
            verify(o[data.name] !== undefined)
            compare(o[data.name], "app")
        }

        function test_resetShader_data() {
            return [
                { tag: "Material.vertexShader", type: "Material", name: "vertexShader" },
                { tag: "Material.fragmentShader", type: "Material", name: "fragmentShader" },
                { tag: "ShaderFilter.vertexShader", type: "ShaderFilter", name: "vertexShader" },
                { tag: "ShaderFilter.fragmentShader", type: "ShaderFilter", name: "fragmentShader" }
            ]
        }

        function test_resetShader(data) {
            var o = make(data.type + " { }")
            var initial = o[data.name]
            verify(initial !== undefined)
            verify(initial.length > 0)
            o[data.name] = ""
            compare(o[data.name], "")
            o[data.name] = undefined
            compare(o[data.name], initial)
        }

        function test_resetPatternSize() {
            var o = make("Material { patternSize: Qt.size(4, 6) }")
            compare(o.patternSize, Qt.size(4, 6))
            o.patternSize = undefined
            compare(o.patternSize, Qt.size(-1, -1))
        }

        // A reset of the size is allowed, and keeps it.
        function test_resetSize() {
            var o = make("ResizeFilter { property int changes; size: Qt.size(4, 6); onSizeChanged: ++changes }")
            var changes = o.changes
            o.size = undefined
            compare(o.size, Qt.size(4, 6))
            compare(o.changes, changes)
        }
    }
}
