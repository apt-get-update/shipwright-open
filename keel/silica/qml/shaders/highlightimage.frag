// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// HighlightImageBase's tint blend (plugin/cpp/private/highlightimage.cpp), as
// the look spec gives it (design/silica-spec/3-look.adoc, HighlightImageBase):
// p is the premultiplied texel and a its alpha. For each colour channel the
// distance from mid-grey, d = |2 p - a| / max(a, 1/255) (= |2 c - 1| for the
// straight channel c), and m their mean: black and white texels take
// monochromeWeight, mid-greys colorWeight, w = colorWeight (1 - m) +
// monochromeWeight m. The output mixes the texel towards the tint's straight
// RGBA times the texel's alpha by w, times the opacity.
// KeelHighlightImage::tinted() is the same computation for the software
// scene graph; keep the two in step.
#version 440
layout(location = 0) in vec2 v_texCoord;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 tint;          // straight RGBA
    float qt_Opacity;
    float colorWeight;
    float monochromeWeight;
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec4 p = texture(source, v_texCoord);
    float a = p.a;
    vec3 d = abs(2.0 * p.rgb - vec3(a)) / max(a, 1.0 / 255.0);
    float m = (d.r + d.g + d.b) / 3.0;
    float w = colorWeight * (1.0 - m) + monochromeWeight * m;
    fragColor = mix(p, tint * a, w) * qt_Opacity;
}
