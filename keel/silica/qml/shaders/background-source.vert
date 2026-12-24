// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's source programs (plugin/cpp/private/background.cpp: default,
// glassMaterial, blur, monochrome), vertex stage: Material's default vertex
// stage as Keel's Silica spec describes it (6-background-gpu.adoc, section 2,
// "shader defaults"), with Silica's main around it: the position through
// positionMatrix, the clip position through sourceMatrix (sourceCoord) and
// patternMatrix (patternCoord), and the corner coordinate forwarded for the
// rounded edge. One uniform block for all four programs; each fragment
// stage reads its part. The blur material's own vertex text computes only
// sourceCoord: its patternMatrix stays zero, so the extra varying is unused.
#version 440
layout(location = 0) in vec4 position;
layout(location = 1) in vec2 silica_cornerAttribute;
layout(location = 0) out vec2 sourceCoord;
layout(location = 1) out vec2 patternCoord;
layout(location = 2) out vec2 silica_corner;
layout(std140, binding = 0) uniform buf {
    mat4 positionMatrix;
    mat4 sourceMatrix;
    mat4 patternMatrix;
    vec4 silica_backgroundClip;
    vec4 color;
    vec4 highlightColor;
    vec2 silica_edge;
    float silica_opacity;
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    gl_Position = positionMatrix * position;
    sourceCoord = (sourceMatrix * gl_Position).xy;
    patternCoord = (patternMatrix * gl_Position).xy;
    silica_corner = silica_cornerAttribute;
}
