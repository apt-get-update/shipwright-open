// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// RoundedWindowCorners' patches (plugin/cpp/private/roundedwindowcorners.cpp),
// written from the behaviour spec (6-background-gpu.adoc, section 7): the
// corner coordinate (item units from the arc centre) passes through, scaled
// to device pixels.
#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 cornerCoord;
layout(location = 0) out vec2 v_corner;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float radius;   // device pixels
    float scale;    // device pixels per item unit
};
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    v_corner = cornerCoord * scale;
    gl_Position = qt_Matrix * qt_Vertex;
}
