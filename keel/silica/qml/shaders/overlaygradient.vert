// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// OverlayGradientBase's quad (plugin/cpp/private/overlaygradient.cpp), as the
// background spec describes it: the texture coordinate is the corner
// coordinate (0/1, 0/1), the colour the bilinear mix of the four corner
// colours by it, times the item's opacity; the noise coordinate is the
// position through noiseMatrix (window pixels over the noise's size).
#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 v_color;
layout(location = 1) out vec2 v_noiseCoord;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 noiseMatrix;
    vec4 topLeft;       // straight RGBA
    vec4 topRight;
    vec4 bottomLeft;
    vec4 bottomRight;
    float qt_Opacity;
    float noiseWeight;
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    vec4 top = mix(topLeft, topRight, qt_MultiTexCoord0.x);
    vec4 bottom = mix(bottomLeft, bottomRight, qt_MultiTexCoord0.x);
    v_color = mix(top, bottom, qt_MultiTexCoord0.y) * qt_Opacity;
    gl_Position = qt_Matrix * qt_Vertex;
    v_noiseCoord = (noiseMatrix * gl_Position).xy;
}
