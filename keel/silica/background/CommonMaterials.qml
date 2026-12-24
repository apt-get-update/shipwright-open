// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// CommonMaterials (Sailfish.Silica.Background, internal): the named
// Background materials every device has, from Keel's Silica spec
// (6-background-gpu.adoc, section 3, "Materials singleton"):
//
// | Name             | Draws (premultiplied "over")                       | Reads                          |
// | glass            | source (clipped), color over it, pattern 10 % over | sourceTexture, patternTexture, color |
// | blur             | source (clipped), color over it                    | sourceTexture, color           |
// | opaqueColor      | flat color, blending false                         | color                          |
// | translucentColor | the same text, blending true                       | color                          |
//
// The uniforms come from the Background's declared properties (the
// materials declare none). PlatformMaterials.qml (a device may replace it)
// adds the device's own; Materials.qml is the public singleton.
// opaqueColor / translucentColor use the texts of Keel's built-in "color"
// program (plugin/cpp/private/background.cpp, compared whitespace-
// simplified): keep the two in step.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

QtObject {
    property var materialNames: ["glass", "blur"]

    property SilicaPrivate.MaterialPrivate glass: GlassMaterial {}

    property SilicaPrivate.MaterialPrivate blur: BlurMaterial {}

    property SilicaPrivate.MaterialPrivate opaqueColor: SilicaPrivate.MaterialPrivate {
        blending: false
        vertexShader: "attribute highp vec4 position;\n" +
            "uniform highp mat4 positionMatrix;\n" +
            "void backgroundMain() {\n" +
            "    gl_Position = positionMatrix * position;\n" +
            "}\n"
        fragmentShader: "uniform lowp vec4 color;\n" +
            "void backgroundMain() {\n" +
            "    gl_FragColor = color;\n" +
            "}\n"
    }

    property SilicaPrivate.MaterialPrivate translucentColor: SilicaPrivate.MaterialPrivate {
        vertexShader: "attribute highp vec4 position;\n" +
            "uniform highp mat4 positionMatrix;\n" +
            "void backgroundMain() {\n" +
            "    gl_Position = positionMatrix * position;\n" +
            "}\n"
        fragmentShader: "uniform lowp vec4 color;\n" +
            "void backgroundMain() {\n" +
            "    gl_FragColor = color;\n" +
            "}\n"
    }
}
