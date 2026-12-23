// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The executor's blur / resample pass for 9+ weights
// (plugin/cpp/private/filteredimage.cpp), written from the behaviour spec
// (6-background-gpu.adoc, section 4: separable passes, per-tap weight
// uniforms, a texel `delta`): the centre fetch times weight0, plus 8 symmetric
// pairs of linear fetches at +-offsetN texels along delta, each times weightN
// (Keel folds kernel weights i and i + 1 into one linear fetch between their
// texels). Premultiplied in, premultiplied out, no blending. runOnCpu() in
// filteredimage.cpp is the same rule for the software scene graph.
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
    vec4 c = texture(sourceTexture, qt_TexCoord) * weight0;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset1)
          + texture(sourceTexture, qt_TexCoord - delta * offset1)) * weight1;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset2)
          + texture(sourceTexture, qt_TexCoord - delta * offset2)) * weight2;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset3)
          + texture(sourceTexture, qt_TexCoord - delta * offset3)) * weight3;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset4)
          + texture(sourceTexture, qt_TexCoord - delta * offset4)) * weight4;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset5)
          + texture(sourceTexture, qt_TexCoord - delta * offset5)) * weight5;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset6)
          + texture(sourceTexture, qt_TexCoord - delta * offset6)) * weight6;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset7)
          + texture(sourceTexture, qt_TexCoord - delta * offset7)) * weight7;
    c += (texture(sourceTexture, qt_TexCoord + delta * offset8)
          + texture(sourceTexture, qt_TexCoord - delta * offset8)) * weight8;
    fragColor = c;
}
