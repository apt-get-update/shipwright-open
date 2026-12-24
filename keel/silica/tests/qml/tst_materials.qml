// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background's material path (plugin/cpp/private/background.cpp,
// background/Material*.qml, GlassMaterial.qml, BlurMaterial.qml) against
// Keel's Silica spec, 6-background-gpu.adoc:
// - section 1 (24/12): Material, GlassMaterial, BlurMaterial, Materials and
//   PlatformMaterials are public names of Sailfish.Silica.Background;
// - section 2 (shader defaults): a Material's texts default to Silica's
//   pair, the source (clipped to its own rectangle) with the pattern tile at
//   10 % over it; GlassMaterial and monochrome keep that vertex stage;
// - section 3: sourceItem's texture is sourceTexture, spread over the screen
//   frame (the window), the clip position scaled by the fill mode
//   (Stretch (1, 1), PreserveAspectWidth (a / t, 1), PreserveAspectSquare
//   (a, min(t, 1 / t))), transparent outside the source's rectangle; no
//   sourceItem: opaque black; no patternItem: the pattern is opaque black
//   (10 % darker); the five materials of the Materials singleton.
// The window is portrait (a = 300 / 400 < 1: no 1 / a scale) and the main
// source is 3 x 4 texels (t = a), so with the default PreserveAspectWidth
// each window pixel shows the texel behind it. Pixels are read over black,
// so a channel is the premultiplied value. Runs on the software scene graph
// (offscreen, sourceItem = an Image) and, as keel_silica_materials_gl, on
// OpenGL under Xvfb (also a live ShaderEffectSource, and a moving parent).
import QtQuick
import QtTest 1.0
import Sailfish.Silica 1.0  // the shaders are in its resources
import Sailfish.Silica.private 1.0 as Private
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 300
    height: 400

    // material-source.xpm, row by row (premultiplied = straight: opaque).
    readonly property var sourceGrid: [
        ["#ff0000", "#00ff00", "#0000ff"],
        ["#ffff00", "#00ffff", "#ff00ff"],
        ["#800000", "#008000", "#000080"],
        ["#ffffff", "#808080", "#000000"]
    ]
    // material-narrow.xpm, one column.
    readonly property var narrowGrid: [["#ff0000"], ["#00ff00"], ["#0000ff"], ["#ffffff"]]

    Image { id: sourceImage; source: "data/material-source.xpm"; visible: false }
    Image { id: narrowImage; source: "data/material-narrow.xpm"; visible: false }
    Image { id: whitePattern; source: "data/background-white.png"; visible: false }

    Material { id: bareMaterial }
    Private.MaterialPrivate { id: privateMaterial }
    GlassMaterial { id: glassMaterial }
    BlurMaterial { id: blurMaterial }

    // A live, window-sized source (GPU only): red above y = 150, blue below.
    Rectangle {
        id: liveRect
        width: root.width
        height: root.height
        color: "blue"
        Rectangle { id: liveTop; width: parent.width; height: 150; color: "red" }
    }
    ShaderEffectSource {
        id: liveSource
        width: root.width
        height: root.height
        sourceItem: liveRect
        hideSource: true
        live: true
        visible: false
    }

    // The strip y = 100 .. 200 over black; the Background moves along it.
    Rectangle {
        id: holder
        y: 100
        width: root.width
        height: 100
        color: "black"
        Background {
            id: bg
            property color color: "transparent"
            property color highlightColor: "#ff0000"
            width: 100
            height: 100
            material: bareMaterial
            sourceItem: sourceImage
        }
    }

    // White behind: the opaque and translucent colour materials.
    Rectangle {
        id: whiteHolder
        y: 250
        width: 100
        height: 60
        color: "white"
        Background {
            id: colorBg
            property color color: Qt.rgba(1, 0, 0, 0.5)
            anchors.fill: parent
            material: Materials.opaqueColor
        }
    }

    // White behind, no sourceItem: the source must read as opaque black
    // (spec P3 Q5), not as nothing (white would show through).
    Rectangle {
        id: noSourceHolder
        x: 150
        y: 250
        width: 100
        height: 60
        color: "white"
        Background {
            id: noSourceBg
            anchors.fill: parent
            material: bareMaterial
            patternItem: whitePattern
        }
    }

    TestCase {
        name: "Materials"
        when: windowShown

        function init() {
            holder.x = 0
            bg.x = 100
            bg.radius = 0
            bg.material = bareMaterial
            bg.sourceItem = sourceImage
            bg.patternItem = null
            bg.fillMode = Background.PreserveAspectWidth
            bg.color = "transparent"
            bg.highlightColor = "#ff0000"
            liveTop.color = "red"
            colorBg.material = Materials.opaqueColor
        }

        function near(actual, expected, tolerance, what) {
            verify(Math.abs(actual - expected) <= tolerance,
                   what + ": " + actual.toFixed(4) + ", spec " + expected.toFixed(4))
        }

        function software() {
            return GraphicsInfo.api === GraphicsInfo.Software
        }

        function grab(item) {
            waitForRendering(item)
            // A source or pattern item's new texture comes one frame later.
            wait(50)
            return grabImage(item)
        }

        // Linear filtering, clamp to edge, transparent outside (0..1)^2.
        function sampleGrid(grid, u, v) {
            if (Math.abs(u - 0.5) > 0.5 || Math.abs(v - 0.5) > 0.5)
                return { r: 0, g: 0, b: 0, a: 0 }
            var rows = grid.length, cols = grid[0].length
            var x = u * cols - 0.5, y = v * rows - 0.5
            var x0 = Math.floor(x), y0 = Math.floor(y)
            var fx = x - x0, fy = y - y0
            function at(i, j) {
                var c = Qt.color(grid[Math.max(0, Math.min(rows - 1, j))][Math.max(0, Math.min(cols - 1, i))])
                return { r: c.r, g: c.g, b: c.b, a: c.a }
            }
            function mix(p, q, f) {
                return { r: p.r * (1 - f) + q.r * f, g: p.g * (1 - f) + q.g * f,
                         b: p.b * (1 - f) + q.b * f, a: p.a * (1 - f) + q.a * f }
            }
            return mix(mix(at(x0, y0), at(x0 + 1, y0), fx), mix(at(x0, y0 + 1), at(x0 + 1, y0 + 1), fx), fy)
        }

        // sourceMatrix at window pixel (x, y) for a texture of aspect t: the
        // screen frame of the clip position scaled by the fill mode's
        // (kx, ky); a < 1 here, so no 1 / a.
        function sourceUV(x, y, fillMode, t) {
            var a = root.width / root.height
            var cx = 2 * (x + 0.5) / root.width - 1
            var cy = 2 * (y + 0.5) / root.height - 1
            var kx = 1, ky = 1
            if (fillMode === Background.PreserveAspectWidth) {
                kx = a / t
            } else if (fillMode === Background.PreserveAspectSquare) {
                kx = a
                ky = Math.min(t, 1 / t)
            }
            return { u: 0.5 * kx * cx + 0.5, v: 0.5 * ky * cy + 0.5 }
        }

        function over(below, top) {
            return { r: below.r * (1 - top.a) + top.r, g: below.g * (1 - top.a) + top.g,
                     b: below.b * (1 - top.a) + top.b, a: below.a * (1 - top.a) + top.a }
        }

        function premultiplied(c) {
            c = Qt.color(c)
            return { r: c.r * c.a, g: c.g * c.a, b: c.b * c.a, a: c.a }
        }

        // The source sample behind window pixel (x, y).
        function sourceAt(x, y, grid, fillMode) {
            var t = grid[0].length / grid.length
            var uv = sourceUV(x, y, fillMode, t)
            return sampleGrid(grid, uv.u, uv.v)
        }

        function expectPixel(image, lx, ly, expected, what) {
            near(image.red(lx, ly) / 255, expected.r, 0.012, what + ", red")
            near(image.green(lx, ly) / 255, expected.g, 0.012, what + ", green")
            near(image.blue(lx, ly) / 255, expected.b, 0.012, what + ", blue")
        }

        readonly property var blackPattern: ({ r: 0, g: 0, b: 0, a: 0.1 })
        readonly property var whitePattern10: ({ r: 0.1, g: 0.1, b: 0.1, a: 0.1 })

        function test_0_backend() {
            console.log("Materials test on graphics API", GraphicsInfo.api)
            verify(true)
        }

        // Section 1: the public names.
        function test_public_names() {
            verify(bareMaterial.vertexShader !== undefined, "Material is a type")
            verify(glassMaterial.fragmentShader !== undefined, "GlassMaterial is a type")
            verify(blurMaterial.fragmentShader !== undefined, "BlurMaterial is a type")
            verify(Materials.glass, "Materials.glass")
            verify(Materials.blur, "Materials.blur")
            verify(Materials.monochrome, "Materials.monochrome")
            verify(Materials.opaqueColor, "Materials.opaqueColor")
            verify(Materials.translucentColor, "Materials.translucentColor")
            compare(Materials.materialNames.length, 3)
            compare(Materials.materialNames[0], "glass")
            compare(Materials.materialNames[1], "blur")
            compare(Materials.materialNames[2], "monochrome")
        }

        // Section 2: the default texts, also for MaterialPrivate; the glass
        // and monochrome materials keep the default vertex stage, blur has
        // its own; the colour pair is one text, blending false / true.
        function test_default_shaders() {
            verify(bareMaterial.vertexShader.length > 0, "not empty")
            verify(bareMaterial.fragmentShader.length > 0, "not empty")
            compare(privateMaterial.vertexShader, bareMaterial.vertexShader)
            compare(privateMaterial.fragmentShader, bareMaterial.fragmentShader)
            compare(glassMaterial.vertexShader, bareMaterial.vertexShader, "GlassMaterial: default vertex stage")
            verify(glassMaterial.fragmentShader !== bareMaterial.fragmentShader, "GlassMaterial: its own fragment")
            compare(Materials.glass.vertexShader, bareMaterial.vertexShader)
            compare(Materials.glass.fragmentShader, glassMaterial.fragmentShader)
            compare(Materials.monochrome.vertexShader, bareMaterial.vertexShader)
            verify(blurMaterial.vertexShader !== bareMaterial.vertexShader, "BlurMaterial: its own vertex stage")
            compare(Materials.blur.vertexShader, blurMaterial.vertexShader)
            compare(Materials.blur.fragmentShader, blurMaterial.fragmentShader)
            compare(Materials.opaqueColor.vertexShader, Materials.translucentColor.vertexShader)
            compare(Materials.opaqueColor.fragmentShader, Materials.translucentColor.fragmentShader)
            compare(Materials.opaqueColor.blending, false)
            compare(Materials.translucentColor.blending, true)
        }

        // A bare Material: the source at the pixel's screen place, the
        // pattern at 10 % over it; without a patternItem the pattern is
        // opaque black (10 % darker).
        function test_bare_material_draws_source() {
            var image = grab(holder)
            var s = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            near(s.g, 1, 0.01, "the probe: texel (1, 1) is cyan")
            expectPixel(image, 150, 50, over(s, blackPattern), "no pattern: 10 % darker")
            bg.patternItem = whitePattern
            image = grab(holder)
            expectPixel(image, 150, 50, over(s, whitePattern10), "white pattern at 10 %")
        }

        function test_no_source_is_black() {
            bg.sourceItem = null
            bg.patternItem = whitePattern
            var image = grab(holder)
            expectPixel(image, 150, 50, over({ r: 0, g: 0, b: 0, a: 1 }, whitePattern10), "opaque black + 10 % white")
        }

        // Over white the black texel and an unbound (transparent) texture
        // differ: 0.1 for opaque black + 10 % white, 1.0 if the source
        // reads as nothing. On GL the black texel needs its first commit.
        function test_no_source_is_opaque_over_white() {
            var image = grab(noSourceHolder)
            expectPixel(image, 50, 30, over({ r: 0, g: 0, b: 0, a: 1 }, whitePattern10),
                        "opaque black + 10 % white over white")
        }

        // The source is spread over the window, not the item: moved, the
        // item shows what lies behind its new place.
        function test_source_at_screen_place() {
            for (var x = 0; x <= 200; x += 100) {
                bg.x = x
                var image = grab(holder)
                for (var ly = 10; ly < 100; ly += 40) {
                    var s = sourceAt(x + 50, 100 + ly, root.sourceGrid, Background.PreserveAspectWidth)
                    expectPixel(image, x + 50, ly, over(s, blackPattern), "x " + x + ", y " + ly)
                }
            }
        }

        // Fill modes map the source only: a narrow source (t = 0.25) under
        // PreserveAspectWidth is a / t = 3 times narrower than the window,
        // centred, transparent outside its rectangle (background2D); under
        // Stretch it covers the window; PreserveAspectSquare (a, min(t, 1/t)).
        function test_fill_modes_and_clip() {
            bg.sourceItem = narrowImage
            bg.patternItem = whitePattern
            var modes = [Background.PreserveAspectWidth, Background.Stretch, Background.PreserveAspectSquare]
            for (var m = 0; m < modes.length; ++m) {
                bg.fillMode = modes[m]
                for (var x = 0; x <= 200; x += 100) {
                    bg.x = x
                    var image = grab(holder)
                    var s = sourceAt(x + 50, 150, root.narrowGrid, modes[m])
                    expectPixel(image, x + 50, 50, over(s, whitePattern10), "fill mode " + modes[m] + ", x " + x)
                }
            }
            // The probe tells the modes apart: outside the narrow source
            // under PreserveAspectWidth, inside it under Stretch.
            var paw = sourceUV(50, 150, Background.PreserveAspectWidth, 0.25)
            verify(paw.u < 0, "PreserveAspectWidth: x 50 is left of the source: " + paw.u)
            var stretch = sourceUV(50, 150, Background.Stretch, 0.25)
            verify(stretch.u > 0 && stretch.u < 1, "Stretch: inside")
        }

        // Materials.glass: the source, color over it, the pattern at 10 %.
        function test_glass() {
            bg.material = Materials.glass
            bg.patternItem = whitePattern
            bg.color = "#80000080"
            var image = grab(holder)
            var s = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            expectPixel(image, 150, 50, over(over(s, premultiplied("#80000080")), whitePattern10), "glass")
            bg.material = glassMaterial
            image = grab(holder)
            expectPixel(image, 150, 50, over(over(s, premultiplied("#80000080")), whitePattern10), "GlassMaterial")
        }

        // Materials.blur: the source, color over it; no pattern.
        function test_blur() {
            bg.material = Materials.blur
            bg.patternItem = whitePattern
            bg.color = "#80000080"
            var image = grab(holder)
            var s = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            expectPixel(image, 150, 50, over(s, premultiplied("#80000080")), "blur: no pattern")
        }

        // Materials.monochrome: grey (0.222, 0.707, 0.071) x highlightColor
        // with the source's alpha, 80 % of it with 20 % of the source, then
        // color over it.
        function test_monochrome() {
            bg.material = Materials.monochrome
            bg.color = "#40000000"
            var image = grab(holder)
            var s = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            var h = premultiplied(bg.highlightColor)
            var grey = 0.222 * s.r + 0.707 * s.g + 0.071 * s.b
            var mixed = { r: grey * h.r * 0.8 + s.r * 0.2, g: grey * h.g * 0.8 + s.g * 0.2,
                          b: grey * h.b * 0.8 + s.b * 0.2, a: s.a }
            expectPixel(image, 150, 50, over(mixed, premultiplied("#40000000")), "monochrome")
        }

        // opaqueColor writes opaque (blending false), translucentColor blends.
        function test_color_materials() {
            var image = grab(whiteHolder)
            near(image.red(50, 30) / 255, 0.5, 0.012, "opaqueColor: premultiplied red")
            near(image.green(50, 30) / 255, 0, 0.012, "opaqueColor: nothing of the white")
            colorBg.material = Materials.translucentColor
            image = grab(whiteHolder)
            near(image.red(50, 30) / 255, 1, 0.012, "translucentColor blends: red")
            near(image.green(50, 30) / 255, 0.5, 0.012, "translucentColor blends: green")
        }

        // The source programs keep the rounded corners.
        function test_rounded_corners() {
            bg.radius = 20
            var image = grab(holder)
            compare(image.red(100, 0), 0, "outside the arc")
            compare(image.green(100, 0), 0, "outside the arc")
            var s = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            expectPixel(image, 150, 50, over(s, blackPattern), "centre")
        }

        // GPU: a live ShaderEffectSource is drawn before use, the right way
        // up, and every new picture shows.
        function test_live_source() {
            if (software())
                skip("the software scene graph cannot read an item's texture")
            bg.sourceItem = liveSource
            var image = grab(holder)
            expectPixel(image, 150, 25, over({ r: 1, g: 0, b: 0, a: 1 }, blackPattern), "top: red")
            expectPixel(image, 150, 75, over({ r: 0, g: 0, b: 1, a: 1 }, blackPattern), "bottom: blue")
            liveTop.color = "#00ff00"
            image = grab(holder)
            expectPixel(image, 150, 25, over({ r: 0, g: 1, b: 0, a: 1 }, blackPattern), "the new picture")
        }

        // GPU: the source stays fixed to the screen when a parent moves (no
        // new paint node for the item itself).
        function test_parent_moves() {
            if (software())
                skip("the software picture follows the item")
            grab(holder)
            holder.x = -100
            var image = grab(root)
            // The item is now at window x 0 .. 100 (y 100 .. 200).
            var s = sourceAt(50, 150, root.sourceGrid, Background.PreserveAspectWidth)
            expectPixel(image, 50, 150, over(s, blackPattern), "behind the new place")
            var before = sourceAt(150, 150, root.sourceGrid, Background.PreserveAspectWidth)
            verify(Math.abs(before.r - s.r) + Math.abs(before.g - s.g) + Math.abs(before.b - s.b) > 0.5,
                   "the probe tells the two places apart")
        }
    }
}
