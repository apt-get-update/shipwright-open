// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassItem's quad (plugin/cpp/private/glassitem.cpp), the vertex stage of
// Silica's glass shader as the look spec describes it: the texture
// coordinate passes through, the pattern coordinate is the position through
// patternMatrix, and the orientation is the screen direction of the item's
// x axis (the dashes run along it).
#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_texCoord;
layout(location = 1) out vec2 v_patternCoord;
layout(location = 2) out vec2 v_orientation;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 patternMatrix;
    vec4 color;             // premultiplied
    vec4 backgroundColor;   // premultiplied
    vec3 dash;              // dashLength, dash period, dashOffset (device pixels)
    float qt_Opacity;
    vec2 centersize;        // half-size of the flat core, 0..0.5
    float border;
    float sigma;
    float brightness;
    float size;
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    v_texCoord = qt_MultiTexCoord0;
    v_patternCoord = (patternMatrix * qt_Vertex).xy;
    v_orientation = normalize((qt_Matrix * vec4(1.0, 0.0, 0.0, 0.0)).xy);
    gl_Position = qt_Matrix * qt_Vertex;
}
