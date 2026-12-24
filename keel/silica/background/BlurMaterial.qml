// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// BlurMaterial (Sailfish.Silica.Background): the blur material of Keel's
// Silica spec (6-background-gpu.adoc, section 3, "Materials singleton"):
// its own vertex stage, which passes only the source coordinate, and a
// fragment stage that takes the source sample (clipped to the source's
// rectangle by background2D) and composites the Background's `color` over
// it (premultiplied "over"); no pattern. It tints an already blurred source
// (a FilteredImage as the Background's sourceItem), it does not blur.
// Keel does not compile shaders at run time: these texts are Keel's own,
// written from the spec's words, and match the built-in "blur" program
// (plugin/cpp/private/background.cpp, compared whitespace-simplified):
// keep the two in step.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

SilicaPrivate.MaterialPrivate {
    vertexShader: "attribute highp vec4 position;\n" +
        "uniform highp mat4 positionMatrix;\n" +
        "uniform highp mat4 sourceMatrix;\n" +
        "varying highp vec2 sourceCoord;\n" +
        "void backgroundMain() {\n" +
        "    gl_Position = positionMatrix * position;\n" +
        "    sourceCoord = (sourceMatrix * gl_Position).xy;\n" +
        "}\n"
    fragmentShader: "uniform lowp sampler2D sourceTexture;\n" +
        "uniform lowp vec4 color;\n" +
        "varying highp vec2 sourceCoord;\n" +
        "void backgroundMain() {\n" +
        "    lowp vec4 source = background2D(sourceTexture, sourceCoord);\n" +
        "    gl_FragColor = source * (1.0 - color.a) + color;\n" +
        "}\n"
}
