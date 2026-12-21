// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// RoundedWindowCorners' coverage, from the behaviour spec
// (6-background-gpu.adoc, section 7): a smoothstep over the squared offset
// from the arc centre between (radius - 0.5)^2 and (radius + 0.5)^2, 0 inside
// the arc and 1 outside (a 1 px soft edge), sent as alpha. The pipeline blends
// destination x (1 - alpha): outside the arc the window turns transparent.
// KeelRoundedWindowCorners::coverage() is the same rule for the software
// scene graph; keep the two in step.
#version 440
layout(location = 0) in vec2 v_corner;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float radius;
    float scale;
};
void main()
{
    float inner = max(radius - 0.5, 0.0);
    float coverage = smoothstep(inner * inner, (radius + 0.5) * (radius + 0.5), dot(v_corner, v_corner));
    fragColor = vec4(0.0, 0.0, 0.0, coverage);
}
