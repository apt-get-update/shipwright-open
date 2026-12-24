// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's "default" program, fragment stage (see background-source.vert):
// Material's default fragment stage as Keel's Silica spec describes it
// (6-background-gpu.adoc, section 2, "shader defaults"): the sourceTexture
// sample at sourceCoord, clipped to the source's own rectangle
// (background2D: transparent where the distance from the coordinate to
// silica_backgroundClip.xy exceeds .zw on either axis), with the
// patternTexture sample at patternCoord, scaled to 10 % (all four channels),
// composited over it (premultiplied "over"); times the item's opacity and
// the rounded-edge coverage, as in background-glass.frag.
#version 440
layout(location = 0) in vec2 sourceCoord;
layout(location = 1) in vec2 patternCoord;
layout(location = 2) in vec2 silica_corner;
layout(location = 0) out vec4 fragColor;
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
layout(binding = 1) uniform sampler2D sourceTexture;
layout(binding = 2) uniform sampler2D patternTexture;
vec4 background2D(vec2 coord)
{
    vec4 c = texture(sourceTexture, coord);
    vec2 d = abs(coord - silica_backgroundClip.xy);
    return d.x <= silica_backgroundClip.z && d.y <= silica_backgroundClip.w ? c : vec4(0.0);
}
void main()
{
    vec4 source = background2D(sourceCoord);
    vec4 pattern = texture(patternTexture, patternCoord) * 0.1;
    vec4 c = source * (1.0 - pattern.a) + pattern;
    float coverage = 1.0 - smoothstep(silica_edge.x, silica_edge.y, dot(silica_corner, silica_corner));
    fragColor = c * silica_opacity * coverage;
}
