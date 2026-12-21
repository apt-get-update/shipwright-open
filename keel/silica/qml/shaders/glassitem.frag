// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassItem's glow (plugin/cpp/private/glassitem.cpp) in one pass, the
// fragment stage of Silica's glass shader as the look spec describes it: a
// flat core of half-size centersize, a disc fading over `border`, a Gaussian
// shine of width `sigma`, soft dashes along the item's x axis, the halo in
// backgroundColor and a weight towards `color` raised by brightness, the
// shine, the disc and the pattern's alpha. Colours arrive as straight RGBA;
// dashes are in window pixels (gl_FragCoord).
// KeelGlassItem::render() is the same computation for the software scene
// graph; keep the two in step.
#version 440
layout(location = 0) in vec2 v_texCoord;
layout(location = 1) in vec2 v_patternCoord;
layout(location = 2) in vec2 v_orientation;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 patternMatrix;
    vec4 color;
    vec4 backgroundColor;
    vec3 dash;
    float qt_Opacity;
    vec2 centersize;
    float border;
    float sigma;
    float brightness;
    float size;
};
layout(binding = 1) uniform sampler2D patternTexture;

void main()
{
    float halfSize = size * 0.5;
    float pattern = texture(patternTexture, v_patternCoord).a;
    float dashOpacity = 1.0;
    if (dash.x > halfSize) {
        float t = mod(dot(gl_FragCoord.xy, v_orientation) - dash.z, dash.y);
        dashOpacity = smoothstep(0.0, halfSize, t) * (1.0 - smoothstep(dash.x - halfSize, dash.x, t));
    }
    vec2 d = max(vec2(0.0), abs(v_texCoord - 0.5) - centersize) / (1.0 - 2.0 * centersize);
    float dd = dot(d, d);
    float disc = 1.0 - smoothstep(0.0, 1.0, sqrt(dd) / border);
    float shine = dashOpacity * min(1.0, exp2(-dd / (sigma * sigma)));
    vec4 halo = backgroundColor * shine * (1.0 - disc);
    float weight = dashOpacity * min(1.0, brightness * shine * (1.0 + shine + 2.0 * disc) * 0.25 + shine * pattern);
    fragColor = qt_Opacity * mix(halo, color, weight);
}
