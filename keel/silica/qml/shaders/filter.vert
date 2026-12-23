// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The filter executor's quad (plugin/cpp/private/filteredimage.cpp), written
// from the behaviour spec (6-background-gpu.adoc, section 4 "Executor"): one
// full-target quad, a triangle strip of 4 vertices; `position` is the output
// coordinate (0..1, row 0 first), the texture coordinate the same point of
// sourceRect in the input.
#version 440
layout(location = 0) in vec4 position;
layout(location = 0) out vec2 qt_TexCoord;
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
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    qt_TexCoord = sourceRect.xy + position.xy * sourceRect.zw;
    gl_Position = vec4(position.x * 2.0 - 1.0, (position.y * 2.0 - 1.0) * flipY, 0.0, 1.0);
}
