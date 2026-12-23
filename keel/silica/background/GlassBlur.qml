// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassBlur (Sailfish.Silica.Background): the wallpaper blur, written from
// Keel's Silica spec (design/silica-spec/6-background-gpu.adoc, section 9,
// ANSWERED B17 Q6): a SequenceFilter of three children, in order:
// 1. a ResizeFilter to `size` (default 256 x 256), Fill.PreserveAspectFit,
//    no kernel (the automatic one), maximumScaleFactor left at 8;
// 2. the colour pass, a ShaderFilter with the default vertex text and its
//    own fragment text (HSV: S' = min(1, saturationOffset + S x
//    saturationMultiplier), V' = min(1, valueOffset + V x valueMultiplier),
//    alpha kept), enabled only when one of the four values differs from its
//    default (1, 0, 1, 0);
// 3. a RepeatFilter, `repetitions` (default 2), of one ConvolutionFilter with
//    kernel = KernelPrivate.gaussian(sampleSize, deviation) (defaults
//    SampleSize17, 5).
// Keel does not compile shaders at run time: the fragment text below is
// Keel's own (written from the spec's words) and matches its built-in colour
// program (plugin/cpp/private/filters.cpp, KeelShaderFilter::
// colourFragmentShader, compared whitespace-simplified): keep the two in step.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

SilicaPrivate.SequenceFilterPrivate {
    id: glassBlur

    property int sampleSize: SilicaPrivate.KernelPrivate.SampleSize17
    property real deviation: 5
    property alias kernel: convolution.kernel
    property alias repetitions: repeat.repetitions
    property alias size: resize.size
    property real saturationMultiplier: 1
    property real saturationOffset: 0
    property real valueMultiplier: 1
    property real valueOffset: 0

    SilicaPrivate.ResizeFilterPrivate {
        id: resize
        size: Qt.size(256, 256)
        fillMode: Fill.PreserveAspectFit
    }

    SilicaPrivate.ShaderFilterPrivate {
        id: colour

        property real saturationMultiplier: glassBlur.saturationMultiplier
        property real saturationOffset: glassBlur.saturationOffset
        property real valueMultiplier: glassBlur.valueMultiplier
        property real valueOffset: glassBlur.valueOffset

        enabled: saturationMultiplier !== 1 || saturationOffset !== 0
                 || valueMultiplier !== 1 || valueOffset !== 0
        fragmentShader: "uniform lowp sampler2D sourceTexture;\n" +
            "uniform highp float saturationMultiplier;\n" +
            "uniform highp float saturationOffset;\n" +
            "uniform highp float valueMultiplier;\n" +
            "uniform highp float valueOffset;\n" +
            "varying highp vec2 sourceCoord;\n" +
            "void main() {\n" +
            "    lowp vec4 c = texture2D(sourceTexture, sourceCoord);\n" +
            "    highp float v = max(c.r, max(c.g, c.b));\n" +
            "    highp float d = v - min(c.r, min(c.g, c.b));\n" +
            "    highp float s = d / (v + 1.0e-6);\n" +
            "    highp float h = 0.0;\n" +
            "    if (d > 1.0e-6) {\n" +
            "        if (v == c.r)\n" +
            "            h = (c.g - c.b) / d;\n" +
            "        else if (v == c.g)\n" +
            "            h = 2.0 + (c.b - c.r) / d;\n" +
            "        else\n" +
            "            h = 4.0 + (c.r - c.g) / d;\n" +
            "        if (h < 0.0)\n" +
            "            h += 6.0;\n" +
            "    }\n" +
            "    s = clamp(saturationOffset + s * saturationMultiplier, 0.0, 1.0);\n" +
            "    v = clamp(valueOffset + v * valueMultiplier, 0.0, 1.0);\n" +
            "    highp float i = floor(h);\n" +
            "    highp float f = h - i;\n" +
            "    highp float p = v * (1.0 - s);\n" +
            "    highp float q = v * (1.0 - s * f);\n" +
            "    highp float t = v * (1.0 - s * (1.0 - f));\n" +
            "    highp vec3 rgb;\n" +
            "    if (i < 1.0)\n" +
            "        rgb = vec3(v, t, p);\n" +
            "    else if (i < 2.0)\n" +
            "        rgb = vec3(q, v, p);\n" +
            "    else if (i < 3.0)\n" +
            "        rgb = vec3(p, v, t);\n" +
            "    else if (i < 4.0)\n" +
            "        rgb = vec3(p, q, v);\n" +
            "    else if (i < 5.0)\n" +
            "        rgb = vec3(t, p, v);\n" +
            "    else\n" +
            "        rgb = vec3(v, p, q);\n" +
            "    gl_FragColor = vec4(rgb, c.a);\n" +
            "}\n"
    }

    SilicaPrivate.RepeatFilterPrivate {
        id: repeat
        repetitions: 2

        SilicaPrivate.ConvolutionFilterPrivate {
            id: convolution
            kernel: SilicaPrivate.KernelPrivate.gaussian(glassBlur.sampleSize, glassBlur.deviation)
        }
    }
}
