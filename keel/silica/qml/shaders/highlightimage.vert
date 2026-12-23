// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// HighlightImageBase's tinted image (plugin/cpp/private/highlightimage.cpp):
// the quads Qt Quick's Image builds for its fill mode, drawn with the tint.
// The texture coordinate is the Image's own (it may point into an atlas).
#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_texCoord;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 tint;          // straight RGBA
    float qt_Opacity;
    float colorWeight;
    float monochromeWeight;
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    v_texCoord = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
