// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's built-in "glass" program (plugin/cpp/private/background.cpp),
// vertex stage: the keyboard's glass material of Silica's BSD
// Background/CommonKeyboardMaterials.qml, as Keel's Silica spec describes it
// (6-background-gpu.adoc, "The glass material"), with Silica's main around
// it: the position through positionMatrix, the pattern and noise coordinates
// from the clip position, the colour gradient along the y of transformMatrix
// (the screen frame, 0 at the top, 1 at the bottom) from `color` to 0.7 color + 0.3
// highlightBackgroundColor, and the corner coordinate forwarded for the
// rounded edge. Colours arrive premultiplied.
#version 440
layout(location = 0) in vec4 position;
layout(location = 1) in vec2 silica_cornerAttribute;
layout(location = 0) out vec2 patternCoord;
layout(location = 1) out vec2 noiseCoord;
layout(location = 2) out vec4 gradientColor;
layout(location = 3) out vec2 silica_corner;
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
out gl_PerVertex { vec4 gl_Position; };
void main()
{
    gl_Position = positionMatrix * position;
    patternCoord = (patternMatrix * gl_Position).xy;
    noiseCoord = (noiseMatrix * gl_Position).xy;
    gradientColor = mix(color, color * 0.7 + highlightBackgroundColor * 0.3,
                        (transformMatrix * gl_Position).y);
    silica_corner = silica_cornerAttribute;
}
