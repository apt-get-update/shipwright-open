// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassMaterial (Sailfish.Silica.Background): the glass of Keel's Silica
// spec (6-background-gpu.adoc, section 3, "Materials singleton"): Material's
// default vertex stage (only the fragment text is written), and a fragment
// stage that takes the source sample (clipped to the source's rectangle by
// background2D), composites the Background's `color` over it, then the
// pattern sample at 10 % over that (premultiplied "over"). The uniforms
// come from the Background's own properties (`color`), its sourceItem
// (sourceTexture) and patternItem (patternTexture).
// Keel does not compile shaders at run time: this text is Keel's own,
// written from the spec's words, and matches the built-in "glassMaterial"
// program (plugin/cpp/private/background.cpp, compared whitespace-
// simplified): keep the two in step.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

SilicaPrivate.MaterialPrivate {
    fragmentShader: "uniform lowp sampler2D sourceTexture;\n" +
        "uniform lowp sampler2D patternTexture;\n" +
        "uniform lowp vec4 color;\n" +
        "varying highp vec2 sourceCoord;\n" +
        "varying highp vec2 patternCoord;\n" +
        "void backgroundMain() {\n" +
        "    lowp vec4 source = background2D(sourceTexture, sourceCoord);\n" +
        "    lowp vec4 pattern = texture2D(patternTexture, patternCoord) * 0.1;\n" +
        "    lowp vec4 tinted = source * (1.0 - color.a) + color;\n" +
        "    gl_FragColor = tinted * (1.0 - pattern.a) + pattern;\n" +
        "}\n"
}
