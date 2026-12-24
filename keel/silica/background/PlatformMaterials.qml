// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PlatformMaterials (Sailfish.Silica.Background): the device's Background
// materials, CommonMaterials plus the JP2601's `monochrome` (Keel's Silica
// spec, 6-background-gpu.adoc, section 3, "Materials singleton"); a device
// may replace this file. materialNames: glass, blur, monochrome.
// monochrome keeps Material's default vertex stage; its fragment stage takes
// the source sample (clipped to the source's rectangle by background2D),
// its grey (weights 0.222, 0.707, 0.071) times the Background's
// `highlightColor` with the source's alpha, mixed 80 % with 20 % of the
// source, then the Background's `color` over it (premultiplied "over").
// Keel does not compile shaders at run time: the text is Keel's own,
// written from the spec's words, and matches the built-in "monochrome"
// program (plugin/cpp/private/background.cpp, compared whitespace-
// simplified): keep the two in step.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

CommonMaterials {
    materialNames: ["glass", "blur", "monochrome"]

    property SilicaPrivate.MaterialPrivate monochrome: SilicaPrivate.MaterialPrivate {
        fragmentShader: "uniform lowp sampler2D sourceTexture;\n" +
            "uniform lowp vec4 color;\n" +
            "uniform lowp vec4 highlightColor;\n" +
            "varying highp vec2 sourceCoord;\n" +
            "varying highp vec2 patternCoord;\n" +
            "void backgroundMain() {\n" +
            "    lowp vec4 source = background2D(sourceTexture, sourceCoord);\n" +
            "    lowp float grey = dot(source.rgb, vec3(0.222, 0.707, 0.071));\n" +
            "    lowp vec4 mono = vec4(grey * highlightColor.rgb, source.a);\n" +
            "    lowp vec4 mixed = mono * 0.8 + source * 0.2;\n" +
            "    gl_FragColor = mixed * (1.0 - color.a) + color;\n" +
            "}\n"
    }
}
