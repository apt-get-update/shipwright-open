// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The executor's broken-ShaderFilter pass (plugin/cpp/private/filteredimage.cpp),
// written from the behaviour spec (6-background-gpu.adoc, section 4 B17 Q2):
// a ShaderFilter whose text lacks the `position` attribute or the
// `sourceTexture` uniform still runs, as 0.8 x opaque magenta + 0.2 x the
// input sample (alpha 0.8 + 0.2 x input alpha); output = input size.
// runPointPass() in filteredimage.cpp is the same rule for the software
// scene graph.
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
    fragColor = 0.8 * vec4(1.0, 0.0, 1.0, 1.0) + 0.2 * texture(sourceTexture, qt_TexCoord);
}
