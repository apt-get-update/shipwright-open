// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's built-in "glass" program, fragment stage (see
// background-glass.vert): the pattern at 10 % and then the noise at 3 %
// composited over the gradient (premultiplied "over"), times the item's
// opacity and the rounded-edge coverage: 1 inside the corner arc, 0 outside,
// a 1 px soft edge from silica_edge = ((r - 0.5)^2, (r + 0.5)^2) over the
// squared corner coordinate. The fill passes a corner coordinate of 0 and an
// edge of (1, 2): coverage 1.
#version 440
layout(location = 0) in vec2 patternCoord;
layout(location = 1) in vec2 noiseCoord;
layout(location = 2) in vec4 gradientColor;
layout(location = 3) in vec2 silica_corner;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 positionMatrix;
    mat4 patternMatrix;
    mat4 transformMatrix;
    mat4 noiseMatrix;
    vec4 color;
    vec4 highlightBackgroundColor;
    vec2 silica_edge;
    float silica_opacity;
};
layout(binding = 1) uniform sampler2D patternTexture;
layout(binding = 2) uniform sampler2D noiseTexture;
void main()
{
    vec4 pattern = texture(patternTexture, patternCoord) * 0.1;
    vec4 noise = texture(noiseTexture, noiseCoord) * 0.03;
    vec4 c = gradientColor * (1.0 - pattern.a) + pattern;
    c = c * (1.0 - noise.a) + noise;
    float coverage = 1.0 - smoothstep(silica_edge.x, silica_edge.y, dot(silica_corner, silica_corner));
    fragColor = c * silica_opacity * coverage;
}
