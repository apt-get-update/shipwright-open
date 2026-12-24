// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's "monochrome" program, fragment stage (see
// background-source.vert): the JP2601's Materials.monochrome as Keel's
// Silica spec describes it (6-background-gpu.adoc, section 3, "Materials
// singleton"): the source sample (clipped to the source's rectangle, as in
// background-default.frag), its grey (weights 0.222, 0.707, 0.071) times
// highlightColor with the source's alpha, mixed 80 % with 20 % of the
// source, then `color` over it (premultiplied "over"). Times the item's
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
vec4 background2D(vec2 coord)
{
    vec4 c = texture(sourceTexture, coord);
    vec2 d = abs(coord - silica_backgroundClip.xy);
    return d.x <= silica_backgroundClip.z && d.y <= silica_backgroundClip.w ? c : vec4(0.0);
}
void main()
{
    vec4 source = background2D(sourceCoord);
    float grey = dot(source.rgb, vec3(0.222, 0.707, 0.071));
    vec4 mono = vec4(grey * highlightColor.rgb, source.a);
    vec4 mixed = mono * 0.8 + source * 0.2;
    vec4 c = mixed * (1.0 - color.a) + color;
    float coverage = 1.0 - smoothstep(silica_edge.x, silica_edge.y, dot(silica_corner, silica_corner));
    fragColor = c * silica_opacity * coverage;
}
