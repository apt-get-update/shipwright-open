// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Background and Material (Sailfish.Silica.Background, Sailfish.Silica.private
// MaterialPrivate; plugin/cpp/private/background.cpp) against Keel's Silica
// spec, 6-background-gpu.adoc sections 2 and 3 (with agent A's answers): the
// API and its defaults (fillMode PreserveAspectWidth), the setter rules, when
// nothing is drawn, the geometry (octagon fill + corner triangles: every
// pixel once, rounded edge 1 - smoothstep((r - 0.5)^2, (r + 0.5)^2, d^2),
// corners not rounded square), the plain / opacity / rounded programs, the
// material winning over the item, and the keyboard's glass material of
// Silica's BSD Background/KeyboardBackground.qml and
// CommonKeyboardMaterials.qml (gradient along transformMatrix's y, the screen
// frame turned by the transformItem and scaled by 1 / aspect for
// PreserveAspectWidth, from color to 0.7 color + 0.3
// highlightBackgroundColor; the pattern tiled from the screen centre, linear,
// over it at 10 %; the noise at 3 %).
// Pixels are read over black, so a channel is the premultiplied value.
// Runs on the software scene graph (offscreen) and, as
// keel_silica_background_gl, on OpenGL under Xvfb. Corners are
// background/Corners.qml's flags (BottomRight 4, BottomLeft 8); ColorBackground
// and the Corners values themselves are tst_background.qml's.
import QtQuick
import QtTest 1.0
import Sailfish.Silica 1.0  // the shaders are in its resources
import Sailfish.Silica.private 1.0 as Private
import Sailfish.Silica.Background 1.0

Item {
    id: root
    // Wider than high: aspect a = 600 / 420 >= 1, so PreserveAspectWidth
    // scales the transformMatrix frame by 1 / a.
    width: 600
    height: 420
    readonly property real aspect: width / height

    readonly property string colorVertex: "attribute highp vec4 position; uniform highp mat4 positionMatrix; void backgroundMain() { gl_Position = positionMatrix * position; }"
    readonly property string colorFragment: "
        uniform lowp vec4 color;
        void backgroundMain() {
            gl_FragColor = color;
        }"
    readonly property url clearImage: Qt.resolvedUrl("data/glass-clear.png")
    readonly property url whiteImage: Qt.resolvedUrl("data/background-white.png")
    readonly property url stripesImage: Qt.resolvedUrl("data/background-stripes.png")

    Private.MaterialPrivate {
        id: colorMaterial
        vertexShader: root.colorVertex
        fragmentShader: root.colorFragment
    }

    // The same program with a `color` of its own: it wins over the item's.
    Private.MaterialPrivate {
        id: greenMaterial
        property color color: "#00ff00"
        vertexShader: root.colorVertex
        fragmentShader: root.colorFragment
    }

    Private.MaterialPrivate {
        id: opaqueMaterial
        blending: false
        vertexShader: root.colorVertex
        fragmentShader: root.colorFragment
    }

    // The glass material's own shaders, with a noise texture of the test's.
    Private.MaterialPrivate {
        id: glassMaterial
        property url noiseTexture: root.clearImage
        property var noiseMatrix: Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        vertexShader: KeyboardMaterials.glass.vertexShader
        fragmentShader: KeyboardMaterials.glass.fragmentShader
    }

    Private.MaterialPrivate { id: probeMaterial }

    Rectangle {
        id: colorHolder
        width: 100
        height: 60
        color: "black"
        Background {
            id: colored
            property color color: Qt.rgba(1, 0, 0, 0.5)
            width: colorHolder.width
            height: colorHolder.height
            material: colorMaterial
            radius: 20
        }
    }

    Rectangle {
        id: frame
        x: 120
        width: 200
        height: 400
        color: "black"
        KeyboardBackground {
            id: keyboard
            width: 200
            height: 100
            color: "#204060"
            highlightBackgroundColor: "#ffffff"
            pattern: root.clearImage
            transformItem: frame
        }
    }

    Rectangle {
        id: glassHolder
        y: 120
        width: 100
        height: 100
        color: "black"
        Background {
            id: glass
            property color color: "#406080"
            property color highlightBackgroundColor: "#c0c0c0"
            anchors.fill: parent
            material: glassMaterial
            patternItem: patternImage
            Image {
                id: patternImage
                source: root.clearImage
                visible: false
            }
        }
    }

    Background { id: probe }

    // White behind: a blended half-transparent red keeps green, an opaque
    // write does not.
    Rectangle {
        id: whiteHolder
        x: 340
        width: 100
        height: 60
        color: "white"
        Background {
            id: opaqueFill
            property color color: Qt.rgba(1, 0, 0, 0.5)
            anchors.fill: parent
            material: opaqueMaterial
            radius: 20
        }
    }

    // A transform item turned a quarter clockwise (the page in landscape).
    Item { id: turned; rotation: 90 }

    Component { id: itemComponent; Item {} }

    SignalSpy { id: radiusSpy; target: probe; signalName: "radiusChanged" }
    SignalSpy { id: cornersSpy; target: probe; signalName: "roundedCornersChanged" }
    SignalSpy { id: fillSpy; target: probe; signalName: "fillModeChanged" }
    SignalSpy { id: patternSpy; target: probe; signalName: "patternItemChanged" }
    SignalSpy { id: materialSpy; target: probeMaterial; signalName: "materialChanged" }
    SignalSpy { id: bindingsSpy; target: glassMaterial; signalName: "propertyBindingsChanged" }

    TestCase {
        name: "BackgroundMaterial"
        when: windowShown

        function init() {
            colored.radius = 20
            colored.roundedCorners = Corners.All
            colored.opacity = 1
            colored.color = Qt.rgba(1, 0, 0, 0.5)
            colored.material = colorMaterial
            colored.width = Qt.binding(function() { return colorHolder.width })
            colorMaterial.visible = true
            colorMaterial.fragmentShader = root.colorFragment
            glass.patternItem = patternImage
            patternImage.source = root.clearImage
            glassMaterial.noiseTexture = root.clearImage
            glassMaterial.patternSize = Qt.size(-1, -1)
            glass.fillMode = Background.PreserveAspectWidth
            glass.transformItem = null
            opaqueFill.opacity = 1
        }

        function near(actual, expected, tolerance, what) {
            verify(Math.abs(actual - expected) <= tolerance,
                   what + ": " + actual.toFixed(4) + ", spec " + expected.toFixed(4))
        }

        // The rounded edge: coverage of a pixel centre at squared offset d2.
        function coverage(d2, r) {
            var lo = Math.pow(r - 0.5, 2)
            var hi = Math.pow(r + 0.5, 2)
            var t = Math.max(0, Math.min(1, (d2 - lo) / (hi - lo)))
            return 1 - t * t * (3 - 2 * t)
        }

        // transformMatrix's y at window pixel (x, y): from the screen centre
        // in screen heights, turned by the transform item, + 0.5, then 1 / a
        // for PreserveAspectWidth (a >= 1 here).
        function frameY(x, y, fillMode, quarterTurn) {
            var dx = (x + 0.5 - root.width / 2) / root.height
            var dy = (y + 0.5 - root.height / 2) / root.height
            // The turned item's y axis points left on the screen: (-1, 0).
            var t = (quarterTurn ? -dx : dy) + 0.5
            return fillMode === Background.PreserveAspectWidth ? t / root.aspect : t
        }

        // The glass gradient's green at window pixel (x, y).
        function glassGreen(x, y, fillMode, quarterTurn) {
            var c = Qt.color("#406080"), h = Qt.color("#c0c0c0")
            var t = frameY(x, y, fillMode, quarterTurn)
            return c.g * (1 - t) + (0.7 * c.g + 0.3 * h.g) * t
        }

        function grab(item) {
            waitForRendering(item)
            // A pattern item's new texture comes one frame later (queued).
            wait(50)
            return grabImage(item)
        }

        function test_0_backend() {
            // Which path this run takes (software or a GPU program).
            console.log("Background test on graphics API", GraphicsInfo.api)
            verify(true)
        }

        function test_material_api() {
            var m = probeMaterial
            // Silica's default pair, not empty (spec section 2, 24/12): a
            // bare material draws the source with the pattern over it.
            verify(m.vertexShader.length > 0, "a default vertex text")
            verify(m.fragmentShader.length > 0, "a default fragment text")
            verify(m.vertexShader.indexOf("backgroundMain") >= 0, "the default vertex text defines backgroundMain")
            verify(m.fragmentShader.indexOf("background2D") >= 0, "the default fragment text samples the source")
            compare(m.patternSize.width, -1, "patternSize invalid")
            compare(m.patternSize.height, -1, "patternSize invalid")
            compare(m.blending, true)
            compare(m.visible, true)
            var signals = ["vertexShaderChanged", "fragmentShaderChanged", "propertyBindingsChanged",
                           "patternSizeChanged", "meshResolutionChanged", "blendingChanged",
                           "visibleChanged", "materialChanged"]
            for (var i = 0; i < signals.length; ++i)
                compare(typeof m[signals[i]], "function", signals[i])
        }

        function test_material_changes() {
            materialSpy.clear()
            probeMaterial.vertexShader = "x"
            compare(materialSpy.count, 1, "a shader change is a material change")
            probeMaterial.vertexShader = "x"
            compare(materialSpy.count, 1, "an equal text is no change")
            probeMaterial.vertexShader = ""
            compare(materialSpy.count, 2)
        }

        function test_background_api() {
            compare(probe.material, null)
            compare(probe.patternItem, null)
            compare(probe.sourceItem, null)
            compare(probe.transformItem, null)
            compare(probe.radius, 0)
            compare(probe.roundedCorners, Corners.All, "all corners")
            // The item's corner bits are the Corners flags.
            compare(Corners.BottomRight, 4)
            compare(Corners.BottomLeft, 8)
            compare(probe.fillMode, Background.PreserveAspectWidth, "native default")
            compare(Background.Stretch, 0)
            compare(Background.PreserveAspectWidth, 1)
            compare(Background.PreserveAspectSquare, 2)
            // A Silica item: KeyboardBackground reads its palette.
            verify(probe.palette.highlightDimmerColor !== undefined, "palette")
        }

        function test_setters_ignore_equal_values() {
            radiusSpy.clear(); cornersSpy.clear(); fillSpy.clear()
            probe.radius = 4
            probe.radius = 4
            compare(radiusSpy.count, 1)
            probe.roundedCorners = Corners.TopLeft | Corners.TopRight
            probe.roundedCorners = Corners.TopLeft | Corners.TopRight
            compare(cornersSpy.count, 1)
            probe.fillMode = Background.PreserveAspectSquare
            probe.fillMode = Background.PreserveAspectSquare
            compare(fillSpy.count, 1)
            probe.radius = 0
            probe.roundedCorners = Corners.All
            probe.fillMode = Background.PreserveAspectWidth
        }

        function test_item_destroyed() {
            var item = itemComponent.createObject(root)
            patternSpy.clear()
            probe.patternItem = item
            compare(patternSpy.count, 1)
            item.destroy()
            tryCompare(probe, "patternItem", null)
            compare(patternSpy.count, 2, "the change signal when the item dies")
        }

        function test_fill_and_corners() {
            var image = grab(colorHolder)
            near(image.red(50, 30) / 255, 0.5, 0.01, "centre: premultiplied colour")
            compare(image.red(0, 0), 0, "outside the arc")
            compare(image.red(99, 59), 0, "outside the arc, bottom right")
            // Inside a corner patch but inside the arc: covered once, as the fill.
            near(image.red(17, 17) / 255, 0.5, 0.01, "corner patch inside the arc")
            near(image.red(5, 30) / 255, 0.5, 0.01, "left edge between the corners")
            // The soft edge along the top-left diagonal.
            for (var i = 0; i < 20; ++i) {
                var d = 20 - (i + 0.5)
                var c = coverage(2 * d * d, 20)
                near(image.red(i, i) / 255, 0.5 * c, 0.012, "diagonal " + i)
            }
            // The 1 px edge: full coverage at r - 0.5, none at r + 0.5.
            near(coverage(19.5 * 19.5, 20), 1, 1e-9, "spec edge, inside")
            near(coverage(20.5 * 20.5, 20), 0, 1e-9, "spec edge, outside")
        }

        function test_square_corners() {
            colored.roundedCorners = Corners.TopLeft
            var image = grab(colorHolder)
            compare(image.red(0, 0), 0, "top left rounded")
            near(image.red(99, 0) / 255, 0.5, 0.01, "top right square")
            near(image.red(99, 59) / 255, 0.5, 0.01, "bottom right square")
            near(image.red(0, 59) / 255, 0.5, 0.01, "bottom left square")
            colored.roundedCorners = Corners.BottomRight | Corners.BottomLeft
            image = grab(colorHolder)
            near(image.red(0, 0) / 255, 0.5, 0.01, "top left square")
            compare(image.red(99, 59), 0, "bottom right rounded")
            compare(image.red(0, 59), 0, "bottom left rounded")
            colored.roundedCorners = Corners.BottomRight
            image = grab(colorHolder)
            compare(image.red(99, 59), 0, "BottomRight alone: bottom right rounded")
            near(image.red(0, 59) / 255, 0.5, 0.01, "BottomRight alone: bottom left square")
            colored.roundedCorners = Corners.BottomLeft
            image = grab(colorHolder)
            compare(image.red(0, 59), 0, "BottomLeft alone: bottom left rounded")
            near(image.red(99, 59) / 255, 0.5, 0.01, "BottomLeft alone: bottom right square")
            colored.roundedCorners = Corners.None
            image = grab(colorHolder)
            near(image.red(0, 0) / 255, 0.5, 0.01, "no corner rounded")
        }

        // Every pixel once: along the chamfer of a square corner (the fill's
        // octagon edge meets the corner triangle) the colour is the fill's,
        // never blended twice (0.75 over black).
        function test_covered_once() {
            colored.roundedCorners = Corners.TopRight
            var image = grab(colorHolder)
            for (var x = 0; x < 20; ++x) {
                near(image.red(x, 19 - x) / 255, 0.5, 0.01, "top left chamfer x=" + x)
                near(image.red(x, 20 - x) / 255, 0.5, 0.01, "top left chamfer, below x=" + x)
            }
            compare(image.red(99, 0), 0, "top right rounded")
        }

        // r = radius when roundedCorners != 0: no corners rounded = no radius.
        function test_radius_needs_corners() {
            colored.roundedCorners = Corners.None
            colored.radius = 25
            var image = grab(colorHolder)
            near(image.red(0, 0) / 255, 0.5, 0.01, "square")
            near(image.red(99, 59) / 255, 0.5, 0.01, "square")
        }

        // Programs: the fill is plain at full opacity (a material without
        // blending writes opaque), the opacity variant below 0.999 (always
        // blending); the corner node always blends.
        function test_plain_and_opacity_variants() {
            var image = grab(whiteHolder)
            near(image.red(50, 30) / 255, 0.5, 0.01, "plain, no blending: red")
            near(image.green(50, 30) / 255, 0, 0.01, "plain, no blending: nothing of the white")
            near(image.green(99, 0) / 255, 1, 0.01, "corner outside the arc: blended, white")
            near(image.green(8, 8) / 255, 0.5, 0.01, "corner triangle inside the arc: blended over white")
            opaqueFill.opacity = 0.5
            image = grab(whiteHolder)
            near(image.red(50, 30) / 255, 1, 0.012, "opacity variant blends: red")
            near(image.green(50, 30) / 255, 0.75, 0.012, "opacity variant blends: green")
        }

        // Same-name properties: the material's wins over the item's.
        function test_material_wins() {
            colored.material = greenMaterial
            var image = grab(colorHolder)
            near(image.red(50, 30) / 255, 0, 0.01, "not the item's red")
            near(image.green(50, 30) / 255, 1, 0.01, "the material's green")
        }

        function test_opacity() {
            colored.opacity = 0.5
            var image = grab(colorHolder)
            near(image.red(50, 30) / 255, 0.25, 0.012, "opacity scales the colour")
        }

        function test_nothing_drawn() {
            colored.material = null
            compare(grab(colorHolder).red(50, 30), 0, "no material")
            colored.material = colorMaterial
            colorMaterial.visible = false
            compare(grab(colorHolder).red(50, 30), 0, "material not visible")
            colorMaterial.visible = true
            colorMaterial.fragmentShader = ""
            compare(grab(colorHolder).red(50, 30), 0, "empty shader")
            colorMaterial.fragmentShader = root.colorFragment
            colored.width = 0
            compare(grab(colorHolder).red(50, 30), 0, "no width")
        }

        function test_unknown_program() {
            ignoreWarning(/not one of Keel's built-in programs/)
            colorMaterial.fragmentShader = "uniform lowp vec4 color; void backgroundMain() { gl_FragColor = color * 0.5; }"
            compare(grab(colorHolder).red(50, 30), 0, "a program Keel has not built: nothing")
        }

        // The keyboard: gradient along transformMatrix's y (screen frame,
        // here 1 / a for its default PreserveAspectWidth), under the module's
        // noise.png at 3 %: g x 0.97 + 0.03 x noise, noise in 0..1.
        function test_keyboard_gradient() {
            var image = grab(frame)
            var c = Qt.color("#204060")
            function inNoise(actual, g, what) {
                verify(actual >= g * 0.97 - 0.01 && actual <= g * 0.97 + 0.03 + 0.01,
                       what + ": " + actual.toFixed(4) + ", spec " + (g * 0.97).toFixed(4)
                       + " .. " + (g * 0.97 + 0.03).toFixed(4))
            }
            compare(keyboard.fillMode, Background.PreserveAspectWidth)
            for (var y = 0; y < 100; y += 11) {
                var t = frameY(frame.x + 100, y, Background.PreserveAspectWidth, false)
                inNoise(image.red(100, y) / 255, c.r * (1 - t) + (0.7 * c.r + 0.3) * t, "red at y " + y)
                inNoise(image.blue(100, y) / 255, c.b * (1 - t) + (0.7 * c.b + 0.3) * t, "blue at y " + y)
            }
            compare(keyboard.material, KeyboardMaterials.glass, "the glass material")
            // The noise varies from pixel to pixel (it is drawn).
            var values = {}
            for (var x = 0; x < 64; ++x)
                values[image.green(x, 50)] = true
            verify(Object.keys(values).length > 3, "noise: " + Object.keys(values).length + " values")
        }

        // No transform item: the screen frame, not the item's.
        function test_glass_gradient_screen_frame() {
            var image = grab(glassHolder)
            var top = glassGreen(50, glassHolder.y, Background.PreserveAspectWidth, false)
            var bottom = glassGreen(50, glassHolder.y + 99, Background.PreserveAspectWidth, false)
            near(image.green(50, 0) / 255, top, 0.012, "top")
            near(image.green(50, 99) / 255, bottom, 0.012, "bottom")
        }

        // fillMode Stretch: no 1 / a on the frame (black to white colours
        // here, so the gradient is 0.3 t and the two modes differ).
        function test_glass_fill_mode() {
            glass.color = "black"
            glass.highlightBackgroundColor = "white"
            var y = glassHolder.y + 99
            var stretch = 0.3 * frameY(50, y, Background.Stretch, false)
            var width = 0.3 * frameY(50, y, Background.PreserveAspectWidth, false)
            verify(stretch - width > 0.04, "the probe tells the two apart")
            var image = grab(glassHolder)
            near(image.green(50, 99) / 255, width, 0.012, "PreserveAspectWidth, bottom (clear pattern and noise)")
            glass.fillMode = Background.Stretch
            image = grab(glassHolder)
            near(image.green(50, 99) / 255, stretch, 0.012, "Stretch, bottom")
            glass.color = "#406080"
            glass.highlightBackgroundColor = "#c0c0c0"
        }

        // A turned transform item turns the frame: the gradient runs along
        // the screen's x (right to left), not its y.
        function test_glass_transform_item() {
            glass.transformItem = turned
            var image = grab(glassHolder)
            for (var x = 0; x < 100; x += 33) {
                near(image.green(x, 10) / 255, glassGreen(x, glassHolder.y + 10, Background.PreserveAspectWidth, true),
                     0.012, "turned, x " + x)
                near(image.green(x, 90) / 255, image.green(x, 10) / 255, 0.006, "turned: same along y, x " + x)
            }
        }

        function test_glass_pattern() {
            patternImage.source = root.whiteImage
            var image = grab(glassHolder)
            var g = glassGreen(50, glassHolder.y + 50, Background.PreserveAspectWidth, false)
            near(image.green(50, 50) / 255, g * 0.9 + 0.1, 0.012, "pattern over at 10 %")
        }

        // The pattern is tiled from the screen centre at patternSize (here
        // 200 x 200 from a 2 x 1 black | white texture), linear, repeated.
        function test_glass_pattern_linear_screen_tiled() {
            patternImage.source = root.stripesImage
            glassMaterial.patternSize = Qt.size(200, 200)
            var image = grab(glassHolder)
            for (var x = 60; x < 100; x += 7) {
                var u = (x + 0.5 - root.width / 2) / 200
                var s = u * 2 - 0.5
                var i = Math.floor(s), f = s - i
                function white(n) { return ((n % 2) + 2) % 2 === 1 ? 1 : 0 }
                var w = white(i) * (1 - f) + white(i + 1) * f
                var g = glassGreen(x, glassHolder.y + 50, Background.PreserveAspectWidth, false)
                near(image.green(x, 50) / 255, g * 0.9 + 0.1 * w, 0.012, "linear pattern x " + x)
            }
        }

        function test_glass_noise() {
            glassMaterial.noiseTexture = root.whiteImage
            var image = grab(glassHolder)
            var g = glassGreen(50, glassHolder.y + 50, Background.PreserveAspectWidth, false)
            near(image.green(50, 50) / 255, g * 0.97 + 0.03, 0.012, "noise over at 3 %")
        }

        // Extra properties are uniforms: a change of the item's or the
        // material's redraws.
        function test_uniforms_follow_properties() {
            var image = grab(colorHolder)
            near(image.red(50, 30) / 255, 0.5, 0.01, "before")
            colored.color = Qt.rgba(0, 1, 0, 1)
            image = grab(colorHolder)
            near(image.red(50, 30) / 255, 0, 0.01, "the item's color, red")
            near(image.green(50, 30) / 255, 1, 0.01, "the item's color, green")
            colored.color = Qt.rgba(1, 0, 0, 0.5)
            bindingsSpy.clear()
            glassMaterial.noiseTexture = root.whiteImage
            compare(bindingsSpy.count, 1, "the material's property: propertyBindingsChanged")
        }

        function test_glass_without_pattern() {
            // No pattern texture: the sampler reads opaque black (0, 0, 0, 1).
            glass.patternItem = null
            var image = grab(glassHolder)
            var g = glassGreen(50, glassHolder.y + 50, Background.PreserveAspectWidth, false)
            near(image.green(50, 50) / 255, g * 0.9, 0.012, "black pattern at 10 %")
        }

        // Performance (no spec rule: the picture stays the same). A GPU
        // program gets the opacity from the renderer, so an opacity change
        // makes no new paint node; the software picture carries the opacity
        // and repaints.
        function test_perf_opacity_repaints_only_in_software() {
            grab(colorHolder)
            var before = colored._keelPaintStats().updates
            colored.opacity = 0.6
            grab(colorHolder)
            var after = colored._keelPaintStats().updates
            if (GraphicsInfo.api === GraphicsInfo.Software)
                verify(after > before, "software: the picture repaints, " + before + " -> " + after)
            else
                compare(after, before, "GPU: no updatePaintNode for an opacity change")
        }

        // A repaint with nothing changed gives the GPU node neither new
        // vertices nor a dirty material; a colour dirties only the material,
        // a radius both (the corners' edge is a uniform too).
        function test_perf_dirty_only_on_change() {
            if (GraphicsInfo.api === GraphicsInfo.Software)
                skip("the GPU node's counters")
            grab(colorHolder)
            var s0 = colored._keelPaintStats()
            colored.update()
            grab(colorHolder)
            var s1 = colored._keelPaintStats()
            verify(s1.updates > s0.updates, "update() repainted")
            compare(s1.geometry, s0.geometry, "nothing changed: no new vertices")
            compare(s1.material, s0.material, "nothing changed: no dirty material")
            colored.color = Qt.rgba(0, 0, 1, 0.5)
            grab(colorHolder)
            var s2 = colored._keelPaintStats()
            compare(s2.geometry, s1.geometry, "a colour: no new vertices")
            compare(s2.material, s1.material + 1, "a colour: the material")
            colored.radius = 10
            grab(colorHolder)
            var s3 = colored._keelPaintStats()
            compare(s3.geometry, s2.geometry + 1, "a radius: new vertices")
            compare(s3.material, s2.material + 1, "a radius: the corners' edge")
            colored.color = Qt.rgba(1, 0, 0, 0.5)
        }
    }
}
