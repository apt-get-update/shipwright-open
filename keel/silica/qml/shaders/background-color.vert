// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's built-in "color" program (plugin/cpp/private/background.cpp),
// Keel's: a material whose vertex code only places the vertex
// (gl_Position = positionMatrix * position) and whose fragment code writes
// the uniform `color`. Silica's main around it forwards the corner
// coordinate for the rounded edge (6-background-gpu.adoc, "Shader assembly").
#version 440
layout(location = 0) in vec4 position;
layout(location = 1) in vec2 silica_cornerAttribute;
layout(location = 0) out vec2 silica_corner;
layout(std140, binding = 0) uniform buf {
    mat4 positionMatrix;
    vec4 color;
    vec2 silica_edge;
    float silica_opacity;
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    gl_Position = positionMatrix * position;
    silica_corner = silica_cornerAttribute;
}
