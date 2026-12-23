// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The executor's colour pass (plugin/cpp/private/filteredimage.cpp): Keel's
// built-in program for the wallpaper blur's ShaderFilter text
// (KeelShaderFilter::colourFragmentShader, background/GlassBlur.qml),
// written from the behaviour spec (6-background-gpu.adoc, section 9 B17 Q6):
// the sample's rgb to HSV (hexcone: V = max, S = (V - min) / V, H by
// sector; small epsilons avoid 0/0), S' = clamp(saturationOffset + S x
// saturationMultiplier), V' = clamp(valueOffset + V x valueMultiplier), back
// to rgb, alpha kept. On the texel as sampled: premultiplied rgb, no
// unpremultiply, alpha copied (B18 Q13). runColour() in filteredimage.cpp is
// the same rule for the software scene graph.
#version 440
layout(location = 0) in vec2 qt_TexCoord;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    vec4 sourceRect;  // the input part read: x, y, width, height (0..1)
    vec2 delta;       // one input texel along the pass's axis
    float flipY;      // 1, or -1 where NDC and framebuffer y disagree
    float weight0;    // the centre fetch
    float weight1; float weight2; float weight3; float weight4;
    float weight5; float weight6; float weight7; float weight8;
    float offset1; float offset2; float offset3; float offset4;
    float offset5; float offset6; float offset7; float offset8;
    // The colour pass (filter-colour.frag): HSV scale and offset.
    float saturationMultiplier; float saturationOffset;
    float valueMultiplier; float valueOffset;
};
layout(binding = 1) uniform sampler2D sourceTexture;
void main()
{
    vec4 c = texture(sourceTexture, qt_TexCoord);
    float v = max(c.r, max(c.g, c.b));
    float d = v - min(c.r, min(c.g, c.b));
    float s = d / (v + 1.0e-6);
    float h = 0.0;
    if (d > 1.0e-6) {
        if (v == c.r)
            h = (c.g - c.b) / d;
        else if (v == c.g)
            h = 2.0 + (c.b - c.r) / d;
        else
            h = 4.0 + (c.r - c.g) / d;
        if (h < 0.0)
            h += 6.0;
    }
    s = clamp(saturationOffset + s * saturationMultiplier, 0.0, 1.0);
    v = clamp(valueOffset + v * valueMultiplier, 0.0, 1.0);
    float i = floor(h);
    float f = h - i;
    float p = v * (1.0 - s);
    float q = v * (1.0 - s * f);
    float t = v * (1.0 - s * (1.0 - f));
    vec3 rgb;
    if (i < 1.0)
        rgb = vec3(v, t, p);
    else if (i < 2.0)
        rgb = vec3(q, v, p);
    else if (i < 3.0)
        rgb = vec3(p, v, t);
    else if (i < 4.0)
        rgb = vec3(p, q, v);
    else if (i < 5.0)
        rgb = vec3(t, p, v);
    else
        rgb = vec3(v, p, q);
    fragColor = vec4(rgb, c.a);
}
