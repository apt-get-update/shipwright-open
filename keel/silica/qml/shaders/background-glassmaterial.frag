// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's "glassMaterial" program, fragment stage (see
// background-source.vert): Materials.glass / GlassMaterial as Keel's Silica
// spec describes it (6-background-gpu.adoc, section 3, "Materials
// singleton"): the source sample (clipped to the source's rectangle, as in
// background-default.frag), then `color` over it, then the pattern sample
// at 10 % over that (premultiplied "over" each time); times the item's
// opacity and the rounded-edge coverage.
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
    vec4 tinted = source * (1.0 - color.a) + color;
    vec4 c = tinted * (1.0 - pattern.a) + pattern;
    float coverage = 1.0 - smoothstep(silica_edge.x, silica_edge.y, dot(silica_corner, silica_corner));
    fragColor = c * silica_opacity * coverage;
}
