// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's built-in "color" program, fragment stage (see
// background-color.vert): the premultiplied `color`, times the item's
// opacity and the rounded-edge coverage (as in background-glass.frag).
#version 440
layout(location = 0) in vec2 silica_corner;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 positionMatrix;
    vec4 color;
    vec2 silica_edge;
    float silica_opacity;
};
void main()
{
    float coverage = 1.0 - smoothstep(silica_edge.x, silica_edge.y, dot(silica_corner, silica_corner));
    fragColor = color * silica_opacity * coverage;
}
