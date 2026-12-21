// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// OverlayGradientBase's dither (plugin/cpp/private/overlaygradient.cpp), as
// the background spec describes it: the noise's red channel times
// noiseWeight is taken off the colour's alpha (never below zero), and the
// result is written premultiplied.
// KeelOverlayGradient::render() is the same computation for the software
// scene graph; keep the two in step.
#version 440
layout(location = 0) in vec4 v_color;
layout(location = 1) in vec2 v_noiseCoord;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 noiseMatrix;
    vec4 topLeft;
    vec4 topRight;
    vec4 bottomLeft;
    vec4 bottomRight;
    float qt_Opacity;
    float noiseWeight;
};
layout(binding = 1) uniform sampler2D noiseTexture;

void main()
{
    float alpha = max(0.0, v_color.a - texture(noiseTexture, v_noiseCoord).r * noiseWeight);
    fragColor = vec4(v_color.rgb * alpha, alpha);
}
