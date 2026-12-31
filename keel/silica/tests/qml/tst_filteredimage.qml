// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// FilteredImage and its filters (Sailfish.Silica.Background FilteredImage;
// Sailfish.Silica.private KernelPrivate, ConvolutionFilterPrivate,
// ResizeFilterPrivate, SequenceFilterPrivate, RepeatFilterPrivate,
// ShaderFilterPrivate; plugin/cpp/private/filters.cpp and filteredimage.cpp)
// against Keel's Silica spec, 6-background-gpu.adoc section 4 with agent A's
// B15 answers: the Kernel weights (normalised gaussian, deviation 0 =
// (n + 1) * 0.6, fromWeights as given), a blurred step edge read by pixel
// probe against the separable convolution of the kernel, a resize's
// down-sampling (the automatic kernel, linear taps in input texels), the
// resize sizes per Fill mode (QSize::scaled), the order of a sequence,
// RepeatFilter's rounds, a disabled filter, `filtering`, ShaderFilter's rules
// (pass-through defaults, the spec's errors) and the drawing per Image fill
// mode; with agent A's B17 answers: kernel value equality (an equal write
// re-runs nothing), a broken ShaderFilter text drawn as 0.8 magenta + 0.2
// input, a valid text Keel cannot run passed through with one warning,
// RepeatFilter exactly `repetitions` rounds (implicit size: one fold), the
// built-in colour pass (HSV scale/offset, pixel probes against the formula)
// and the Filters singleton's glassBlur / glassBlurDark / glassBlurLight
// (the table, the colour pass enabled only off its defaults, sizes, look);
// with the 24/12 answers (FilteredImage over a live item): over a
// ShaderEffectSource (implicit size 0 x 0) or an item layer the input is the
// source texture, the implicit size 0 x 0, a new picture re-runs the filters
// in the frame that shows it, a zero-sized FilteredImage still runs and is a
// texture source, the result keeps the source upright.
// Runs on the software scene graph (offscreen: the CPU executor; the live
// cases skip there) and, as keel_silica_filters_gl, on OpenGL under Xvfb
// (the RHI passes).
import QtQuick
import QtTest 1.0
import Sailfish.Silica 1.0  // the shaders are in its resources
import Sailfish.Silica.private 1.0 as Private
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 200
    height: 160

    // 32 x 8: black for x < 16, white for x >= 16 (opaque).
    readonly property url stepImage: Qt.resolvedUrl("data/filter-step.png")
    readonly property var blurKernel: Private.KernelPrivate.gaussian(Private.KernelPrivate.SampleSize9, 1.5)

    // A blue backdrop (the window grab is opaque): the step image is grey,
    // so pure blue at a pixel = nothing drawn there.
    Rectangle { anchors.fill: parent; color: "#0000ff" }

    FilteredImage {
        id: plain
        x: 0; y: 0; width: 32; height: 8
        source: root.stepImage
    }

    FilteredImage {
        id: blurred
        x: 0; y: 10; width: 32; height: 8
        source: root.stepImage
        Private.ConvolutionFilterPrivate { id: blurFilter; kernel: root.blurKernel }
    }

    FilteredImage {
        id: repeated
        x: 0; y: 20; width: 32; height: 8
        source: root.stepImage
        Private.RepeatFilterPrivate {
            id: repeat
            repetitions: 2
            Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
        }
    }

    FilteredImage {
        id: twice
        x: 0; y: 30; width: 32; height: 8
        source: root.stepImage
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }

    FilteredImage {
        id: disabled
        x: 0; y: 40; width: 32; height: 8
        source: root.stepImage
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel; enabled: false }
    }

    FilteredImage {
        id: resized
        x: 40; y: 0; width: 20; height: 20
        source: root.stepImage
        Private.ResizeFilterPrivate { id: resize; size: Qt.size(16, 16) }
    }

    FilteredImage {
        id: halved
        x: 40; y: 30; width: 16; height: 8
        source: root.stepImage
        Private.ResizeFilterPrivate { id: halve; size: Qt.size(16, 8) }
    }

    FilteredImage {
        id: sequence
        x: 70; y: 0; width: 20; height: 20
        source: root.stepImage
        Private.SequenceFilterPrivate {
            id: seq
            Private.ResizeFilterPrivate { id: seqFirst; size: Qt.size(16, 16) }
            Private.ResizeFilterPrivate { id: seqSecond; size: Qt.size(8, 4) }
        }
    }

    FilteredImage {
        id: passThrough
        x: 0; y: 50; width: 32; height: 8
        source: root.stepImage
        Private.ShaderFilterPrivate { id: defaultShader }
    }

    FilteredImage {
        id: shaded
        x: 0; y: 60; width: 32; height: 8
        source: root.stepImage
    }

    FilteredImage {
        id: placed
        x: 100; y: 0; width: 64; height: 64
        source: root.stepImage
    }

    Private.ResizeFilterPrivate { id: resizeDefaults }
    Private.ConvolutionFilterPrivate { id: convolutionDefaults }
    Private.RepeatFilterPrivate { id: repeatDefaults }

    GlassBlur { id: defaultBlur }

    SignalSpy { id: kernelSpy; target: blurFilter; signalName: "kernelChanged" }
    SignalSpy { id: filterSpy; target: blurFilter; signalName: "filterChanged" }

    // 4 x 1 opaque colours through GlassBlur's colour text (its uniforms
    // here are the ShaderFilter's own properties).
    FilteredImage {
        id: coloured
        x: 180; y: 150; width: 4; height: 1
        source: Qt.resolvedUrl("data/filter-colour.xpm")
        Private.ShaderFilterPrivate {
            id: colourPass
            property real saturationMultiplier: 1.5
            property real saturationOffset: 0
            property real valueMultiplier: 1
            property real valueOffset: 0
            fragmentShader: Filters.glassBlur.filters[1].fragmentShader
        }
    }

    FilteredImage {
        id: blurredWallpaper
        x: 100; y: 70; width: 32; height: 8
        source: root.stepImage
        filters: [Filters.glassBlur]
    }

    // Repeat 3 of (Resize to 16 x 8, blur) = the unrolled list below.
    FilteredImage {
        id: repeatResize
        x: 0; y: 70; width: 16; height: 8
        source: root.stepImage
        Private.RepeatFilterPrivate {
            repetitions: 3
            Private.ResizeFilterPrivate { size: Qt.size(16, 8) }
            Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
        }
    }

    FilteredImage {
        id: unrolled
        x: 0; y: 80; width: 16; height: 8
        source: root.stepImage
        Private.ResizeFilterPrivate { size: Qt.size(16, 8) }
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }

    Component {
        id: userShader
        Private.ShaderFilterPrivate {
            vertexShader: "attribute highp vec4 position; void main() { gl_Position = position; }"
            fragmentShader: "uniform sampler2D sourceTexture; void main() { gl_FragColor = vec4(1.0); }"
        }
    }

    Component {
        id: badShader
        Private.ShaderFilterPrivate {
            objectName: "probe"
            vertexShader: "void main() { gl_Position = vec4(0.0); }"
            fragmentShader: "void main() { gl_FragColor = vec4(1.0); }"
        }
    }

    // --- Live sources (spec 24/12, "FilteredImage over a live item") ---
    // The same 32 x 8 step as the image, drawn by rectangles: the edge
    // follows liveMover.x.
    Item {
        id: liveContent
        x: 0; y: 90; width: 32; height: 8
        Rectangle { anchors.fill: parent; color: "black" }
        Rectangle { id: liveMover; x: 16; width: parent.width - x; height: parent.height; color: "white" }
    }

    // Zero-sized ShaderEffectSources: not drawn, only read. Each strict
    // (same-frame) test has its own, with one FilteredImage over it.
    ShaderEffectSource { id: sesStrict; sourceItem: liveContent; live: true; width: 0; height: 0 }
    ShaderEffectSource { id: sesShared; sourceItem: liveContent; live: true; width: 0; height: 0 }

    FilteredImage {
        id: liveBlur
        x: 40; y: 90; width: 32; height: 8
        sourceItem: sesStrict
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }

    // Zero-sized and visible: it still runs and provides its texture.
    FilteredImage {
        id: zeroBlur
        x: 80; y: 90; width: 0; height: 0
        sourceItem: sesShared
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }
    FilteredImage {
        id: chained
        x: 80; y: 90; width: 32; height: 8
        sourceItem: zeroBlur
    }

    // Hidden after its source changed (test_live_hidden_draws_nothing).
    ShaderEffectSource { id: sesHidden; sourceItem: liveContent; live: true; width: 0; height: 0 }
    FilteredImage {
        id: hiddenBlur
        x: 120; y: 90; width: 32; height: 8
        sourceItem: sesHidden
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }
    SignalSpy { id: frames; target: root.Window.window; signalName: "frameSwapped" }

    // Fit 128 of the 32 x 8 capture = a 128 x 32 result, drawn at its size.
    FilteredImage {
        id: glassLight
        x: 0; y: 100; width: 0; height: 0
        sourceItem: sesShared
        filters: [Filters.glassBlurLight]
    }
    FilteredImage {
        id: padded
        x: 0; y: 100; width: 140; height: 40
        sourceItem: glassLight
        fillMode: Image.Pad
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
    }

    // An item layer (a texture provider with an implicit size), not drawn
    // itself (opacity 0 above it): only the FilteredImage updates it.
    Item {
        id: hiddenHost
        x: 120; y: 90; width: 32; height: 8
        opacity: 0
        Item {
            id: layered
            implicitWidth: 32; implicitHeight: 8
            width: 32; height: 8
            layer.enabled: true
            Rectangle { anchors.fill: parent; color: "black" }
            Rectangle { id: layerMover; x: 16; width: parent.width - x; height: parent.height; color: "white" }
        }
    }
    FilteredImage {
        id: layerBlur
        x: 160; y: 90; width: 32; height: 8
        sourceItem: layered
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }

    // Top half red, bottom half green: the result keeps the source upright.
    Item {
        id: orientContent
        x: 165; y: 0; width: 16; height: 16
        Rectangle { width: 16; height: 8; color: "#ff0000" }
        Rectangle { y: 8; width: 16; height: 8; color: "#00ff00" }
    }
    ShaderEffectSource { id: sesOrient; sourceItem: orientContent; live: true; width: 0; height: 0 }
    FilteredImage {
        id: liveOrient
        x: 165; y: 20; width: 16; height: 16
        sourceItem: sesOrient
        Private.ConvolutionFilterPrivate { kernel: root.blurKernel }
    }

    TestCase {
        name: "FilteredImage"
        when: windowShown

        function grab(item) {
            waitForRendering(item)
            wait(50)
            return grabImage(item)
        }

        // In tryVerify: grabImage renders the window itself (waitForRendering
        // would wait out its timeout when nothing changes).
        function ready(item) {
            tryVerify(function() { return item.implicitWidth > 0 }, 5000, "the image loads")
        }

        function step(x) {
            return Math.max(0, Math.min(31, x)) >= 16 ? 1 : 0
        }

        // The separable convolution of the step (clamp to edge) at x.
        function stepBlur(weights, x) {
            var v = 0
            var n = weights.length
            for (var k = -(n - 1); k <= n - 1; ++k)
                v += weights[Math.abs(k)] * step(x + k)
            return v
        }

        // A linear fetch of the step at texel coordinate u (centres i + 0.5).
        function fetch(u) {
            var x = u - 0.5
            var i0 = Math.floor(x)
            var f = x - i0
            return step(i0) * (1 - f) + step(i0 + 1) * f
        }

        // The spec's pass: w0 sample(c) + W_j (sample(c - o_j) + sample(c + o_j)).
        function pass(w, u) {
            var v = w[0] * fetch(u)
            for (var j = 1; 2 * j - 1 < w.length; ++j) {
                var a = w[2 * j - 1], b = 2 * j < w.length ? w[2 * j] : 0
                var c = a + b
                if (c === 0)
                    continue
                var o = ((2 * j - 1) * a + 2 * j * b) / c
                v += c * (fetch(u - o) + fetch(u + o))
            }
            return v
        }

        function empty(img, x, y) {
            return img.red(x, y) === 0 && img.green(x, y) === 0 && img.blue(x, y) === 255
        }

        function test_0_backend() {
            console.log("FilteredImage test on graphics API", GraphicsInfo.api)
            verify(true)
        }

        function test_kernel_sample_sizes() {
            var K = Private.KernelPrivate
            compare(K.SampleSize5, 0)
            compare(K.SampleSize33, 7)
            var counts = [3, 5, 7, 9, 11, 13, 15, 17]
            for (var s = 0; s < 8; ++s)
                compare(K.weightCountForSampleSize(s), counts[s], "weight count of size " + s)
            compare(K.weightCountForSampleSize(8), 0)
            compare(K.gaussian(-1).weightCount, 3, "size < 1 -> 3")
            compare(K.gaussian(9).weightCount, 17, "size >= 8 -> 17")
            compare(K.gaussian(K.SampleSize13).sampleSize, K.SampleSize13)
            compare(convolutionDefaults.kernel.weightCount, 0, "a null kernel")
            compare(convolutionDefaults.kernel.sampleSize, 0)
        }

        function test_kernel_gaussian() {
            var K = Private.KernelPrivate
            var k = K.gaussian(K.SampleSize9, 2)
            compare(k.weightCount, 5)
            var w = k.weights
            compare(w.length, 5)
            // r_i = exp(-i^2 / (2 d^2)), normalised: r_0 + 2 sum r_i = 1 (the
            // 1 / (d sqrt(2 pi)) factor cancels).
            var raw = []
            var sum = 0
            for (var i = 0; i < 5; ++i) {
                raw.push(Math.exp(-i * i / 8) / (2 * 2.5066282746310002))
                sum += i === 0 ? raw[i] : 2 * raw[i]
            }
            for (i = 0; i < 5; ++i)
                fuzzyCompare(w[i], raw[i] / sum, 1e-6, "weight " + i)
            fuzzyCompare(w[0] + 2 * (w[1] + w[2] + w[3] + w[4]), 1, 1e-6, "the full kernel sums to 1")
            // Deviation 0: (n + 1) * 0.6.
            var d = K.gaussian(K.SampleSize5)
            compare(d.weightCount, 3)
            fuzzyCompare(d.weights[1] / d.weights[0], Math.exp(-1 / (2 * 2.4 * 2.4)), 1e-6, "sigma 2.4")
            var e = K.gaussian(K.SampleSize33)
            fuzzyCompare(e.weights[1] / e.weights[0], Math.exp(-1 / (2 * 10.8 * 10.8)), 1e-6, "sigma 10.8")
        }

        function test_kernel_from_weights() {
            var K = Private.KernelPrivate
            var k = K.fromWeights([0.5, 0.25])
            compare(k.weightCount, 17, "always 17 weights")
            compare(k.sampleSize, K.SampleSize33)
            fuzzyCompare(k.weights[0], 0.5, 1e-7, "as given")
            fuzzyCompare(k.weights[1], 0.25, 1e-7)
            compare(k.weights[2], 0, "zero-padded")
            compare(k.weights[16], 0)
            var many = []
            for (var i = 0; i < 20; ++i)
                many.push(i)
            var m = K.fromWeights(many)
            compare(m.weightCount, 17, "more are dropped")
            compare(m.weights[16], 16)
        }

        function test_api() {
            compare(plain.filtering, true)
            compare(plain.fillMode, Image.Stretch)
            compare(plain.horizontalAlignment, Image.AlignHCenter)
            compare(plain.verticalAlignment, Image.AlignVCenter)
            compare(plain.sourceItem, null)
            compare(plain.filters.length, 0)
            compare(plain.status, Image.Ready, "Image's loading")
            compare(blurred.filters.length, 1)
            compare(blurFilter.enabled, true)
            compare(resizeDefaults.size.width, -1, "size invalid")
            compare(resizeDefaults.size.height, -1)
            compare(resizeDefaults.fillMode, Fill.Stretch)
            compare(resizeDefaults.maximumScaleFactor, 8)
            compare(repeatDefaults.repetitions, 1)
            repeatDefaults.repetitions = 0
            compare(repeatDefaults.repetitions, 1, "clamped to >= 1")
            compare(seq.filters.length, 2)
            var signals = ["filteringChanged", "filtersChanged", "sourceItemChanged", "fillModeChanged",
                           "horizontalAlignmentChanged", "verticalAlignmentChanged"]
            for (var i = 0; i < signals.length; ++i)
                compare(typeof plain[signals[i]], "function", signals[i])
            compare(typeof plain.invalidateSceneGraph, "function")
            compare(typeof blurFilter.filterChanged, "function")
            compare(typeof defaultShader.attributesChanged, "function")
        }

        function test_unfiltered() {
            ready(plain)
            compare(plain.implicitWidth, 32)
            compare(plain.implicitHeight, 8)
            var img = grab(plain)
            compare(img.red(15, 4), 0)
            compare(img.red(16, 4), 255)
            compare(img.alpha(0, 4), 255)
        }

        function test_blurred_step_edge() {
            ready(blurred)
            compare(blurred.implicitWidth, 32, "a convolution keeps the size")
            var w = root.blurKernel.weights
            compare(w.length, 5)
            var img = grab(blurred)
            for (var x = 10; x <= 21; ++x) {
                var expected = Math.round(255 * stepBlur(w, x))
                var got = img.red(x, 4)
                verify(Math.abs(got - expected) <= 2, "x " + x + ": " + got + " vs " + expected)
                compare(img.green(x, 4), got, "grey")
                compare(img.alpha(x, 4), 255, "opaque stays opaque")
            }
            // The edge is softened on both sides, monotonic.
            verify(img.red(15, 4) > 0 && img.red(16, 4) < 255)
            verify(img.red(13, 4) < img.red(14, 4) && img.red(14, 4) < img.red(15, 4))
            // Vertically uniform: the vertical pass changes nothing here.
            compare(img.red(14, 0), img.red(14, 7))
        }

        function test_filtering_false_shows_source() {
            ready(blurred)
            blurred.filtering = false
            tryVerify(function() { return grabImage(blurred).red(15, 4) === 0 }, 3000, "unfiltered")
            compare(grab(blurred).red(16, 4), 255)
            blurred.filtering = true
            tryVerify(function() { return grabImage(blurred).red(15, 4) > 0 }, 3000, "filtered again")
        }

        function test_kernel_change_reruns() {
            ready(blurred)
            var before = grab(blurred).red(15, 4)
            blurFilter.kernel = Private.KernelPrivate.fromWeights([0.5, 0.25])
            tryVerify(function() { return grabImage(blurred).red(15, 4) !== before }, 3000, "filterChanged re-runs")
            var img = grab(blurred)
            // 0.5 * step(15) + 0.25 * (step(14) + step(16)) = 0.25, as given.
            verify(Math.abs(img.red(15, 4) - 64) <= 1, "0.25: " + img.red(15, 4))
            verify(Math.abs(img.red(16, 4) - 191) <= 1, "0.75: " + img.red(16, 4))
            blurFilter.kernel = root.blurKernel
        }

        function test_repeat() {
            ready(repeated)
            ready(twice)
            var a = grab(repeated)
            var b = grab(twice)
            for (var x = 8; x <= 23; ++x)
                verify(Math.abs(a.red(x, 4) - b.red(x, 4)) <= 1, "repeat 2 = two passes at x " + x)
            // Two rounds blur more than one.
            verify(a.red(12, 4) > grab(blurred).red(12, 4))
            repeat.repetitions = 1
            tryVerify(function() { return grabImage(repeated).red(12, 4) === grab(blurred).red(12, 4) }, 3000,
                      "one round")
            repeat.repetitions = 2
        }

        function test_disabled_filter() {
            ready(disabled)
            var img = grab(disabled)
            compare(img.red(15, 4), 0, "a disabled filter is skipped")
            compare(img.red(16, 4), 255)
        }

        function test_resize_sizes() {
            ready(resized)
            compare(resized.implicitWidth, 16, "stretch: the size")
            compare(resized.implicitHeight, 16)
            resize.fillMode = Fill.PreserveAspectFit
            tryCompare(resized, "implicitHeight", 4)
            compare(resized.implicitWidth, 16, "fit: 32 x 8 into 16 x 16")
            resize.fillMode = Fill.PreserveAspectByExpanding
            tryCompare(resized, "implicitWidth", 64)
            compare(resized.implicitHeight, 16, "by expanding: 32 x 8 over 16 x 16, not cropped")
            resize.size = Qt.size(-1, 5)
            tryCompare(resized, "implicitWidth", 32)
            compare(resized.implicitHeight, 8, "an invalid size keeps the input's")
            resize.size = Qt.size(64, 4)
            resize.fillMode = Fill.Stretch
            tryCompare(resized, "implicitWidth", 64)
            compare(resized.implicitHeight, 4)
            // 32 x 8 -> 4 x 1 at most 2x per step: 16 x 4, 8 x 2, 4 x 1.
            resize.maximumScaleFactor = 2
            resize.size = Qt.size(4, 1)
            tryCompare(resized, "implicitWidth", 4)
            compare(resized.implicitHeight, 1)
            var img = grab(resized)
            verify(img.red(2, 10) < 64 && img.red(17, 10) > 191, img.red(2, 10) + " " + img.red(17, 10))
            resize.maximumScaleFactor = 8
            resize.size = Qt.size(16, 16)
        }

        function test_resize_downsampling() {
            // 32 -> 16 along x without a kernel: the automatic kernel k(2) =
            // gaussian(SampleSize5, 2) along x; along y k(1) on an unchanged
            // (uniform) column. Taps in input texels, linear fetches.
            ready(halved)
            compare(halved.implicitWidth, 16)
            compare(halved.implicitHeight, 8)
            var w = Private.KernelPrivate.gaussian(Private.KernelPrivate.SampleSize5, 2).weights
            var img = grab(halved)
            for (var i = 4; i <= 11; ++i) {
                var expected = Math.round(255 * pass(w, (i + 0.5) * 2))
                var got = img.red(i, 4)
                verify(Math.abs(got - expected) <= 2, "x " + i + ": " + got + " vs " + expected)
            }
            // The same size and no kernel: no pass at all.
            halve.size = Qt.size(32, 8)
            tryCompare(halved, "implicitWidth", 32)
            halved.width = 32
            img = grab(halved)
            compare(img.red(15, 4), 0)
            compare(img.red(16, 4), 255)
            halved.width = 16
            halve.size = Qt.size(16, 8)
        }

        function test_sequence_order() {
            ready(sequence)
            compare(sequence.implicitWidth, 8, "the last filter's size")
            compare(sequence.implicitHeight, 4)
            // Swapped: the output of one feeds the next.
            seqFirst.size = Qt.size(8, 4)
            seqSecond.size = Qt.size(16, 16)
            tryCompare(sequence, "implicitWidth", 16)
            compare(sequence.implicitHeight, 16)
            seqFirst.size = Qt.size(16, 16)
            seqSecond.size = Qt.size(8, 4)
            tryCompare(sequence, "implicitWidth", 8)
            seq.enabled = false
            tryCompare(sequence, "implicitWidth", 32, 3000, "a disabled sequence is skipped")
            seq.enabled = true
        }

        function test_shader_filter() {
            // The defaults: a pass-through (position, textureCoord ->
            // sourceCoord; sourceTexture read there).
            var v = defaultShader.vertexShader
            var f = defaultShader.fragmentShader
            verify(/attribute[^;]*vec4\s+position/.test(v), v)
            verify(/attribute[^;]*vec2\s+textureCoord/.test(v), v)
            verify(v.indexOf("sourceCoord") >= 0)
            verify(f.indexOf("sourceTexture") >= 0 && f.indexOf("sourceCoord") >= 0, f)
            ready(passThrough)
            var img = grab(passThrough)
            compare(img.red(15, 4), 0)
            compare(img.red(16, 4), 255)
            // Empty text: no pass; reset restores the default.
            defaultShader.vertexShader = ""
            compare(defaultShader.vertexShader, "")
            defaultShader.vertexShader = undefined
            compare(defaultShader.vertexShader, v, "reset")
            // The spec's errors, and native's fallback for such a text: the
            // pass still runs as 0.8 opaque magenta + 0.2 the input.
            ignoreWarning("probe vertex shader doesn't specify a \"position\" attribute")
            ignoreWarning("probe fragment shader doesn't specify a \"sourceTexture\" attribute")
            ready(shaded)
            verify(!empty(grab(shaded), 16, 4))
            var bad = createTemporaryObject(badShader, root)
            verify(bad)
            shaded.filters = [bad]
            tryVerify(function() { return grabImage(shaded).green(20, 4) > 40 }, 3000, "magenta over white")
            img = grab(shaded)
            verify(Math.abs(img.red(2, 4) - 204) <= 1 && img.green(2, 4) === 0
                   && Math.abs(img.blue(2, 4) - 204) <= 1,
                   "0.8 magenta over black: " + img.red(2, 4) + " " + img.green(2, 4) + " " + img.blue(2, 4))
            verify(img.red(20, 4) === 255 && Math.abs(img.green(20, 4) - 51) <= 1 && img.blue(20, 4) === 255,
                   "0.8 magenta + 0.2 white: " + img.green(20, 4))
            compare(shaded.implicitWidth, 32, "output = input size")
            // A valid text Keel cannot run: skipped (input passed through),
            // one warning; never "nothing drawn".
            ignoreWarning(/ShaderFilter: Keel does not compile shaders at run time.*the pass is skipped/)
            var user = createTemporaryObject(userShader, root)
            shaded.filters = [user]
            tryVerify(function() { return grabImage(shaded).green(20, 4) === 255 }, 3000, "passed through")
            img = grab(shaded)
            compare(img.red(2, 4), 0)
            compare(img.blue(2, 4), 0, "drawn, not empty")
            compare(img.red(20, 4), 255)
            shaded.filters = []
        }

        // The colour pass's rule on one 0..255 rgb (spec section 9 B17 Q6).
        function hsvScale(rgb, sm, so, vm, vo) {
            var r = rgb[0] / 255, g = rgb[1] / 255, b = rgb[2] / 255
            var v = Math.max(r, g, b)
            var d = v - Math.min(r, g, b)
            var s = d / (v + 1e-6)
            var h = 0
            if (d > 1e-6) {
                h = v === r ? (g - b) / d : v === g ? 2 + (b - r) / d : 4 + (r - g) / d
                if (h < 0)
                    h += 6
            }
            s = Math.max(0, Math.min(1, so + s * sm))
            v = Math.max(0, Math.min(1, vo + v * vm))
            var i = Math.floor(h), f = h - i
            var p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
            var out = i < 1 ? [v, t, p] : i < 2 ? [q, v, p] : i < 3 ? [p, v, t]
                    : i < 4 ? [p, q, v] : i < 5 ? [t, p, v] : [v, p, q]
            return out.map(function(c) { return Math.round(c * 255) })
        }

        function test_colour_pass() {
            // GlassBlur's colour text is Keel's built-in program: it runs
            // (no "cannot run" warning) with its QML properties as uniforms.
            failOnWarning(/Keel does not compile shaders/)
            ready(coloured)
            var colours = [[0xc0, 0x40, 0x40], [0x40, 0x80, 0xc0], [0x80, 0x80, 0x80], [0x20, 0xa0, 0x60]]
            var check = function(sm, so, vm, vo) {
                var img = grab(coloured)
                for (var x = 0; x < 4; ++x) {
                    var e = hsvScale(colours[x], sm, so, vm, vo)
                    var got = [img.red(x, 0), img.green(x, 0), img.blue(x, 0)]
                    for (var c = 0; c < 3; ++c)
                        verify(Math.abs(got[c] - e[c]) <= 2,
                               "pixel " + x + " channel " + c + ": " + got + " vs " + e)
                }
            }
            check(1.5, 0, 1, 0)
            // A uniform change re-runs the filters.
            colourPass.valueMultiplier = 0.85
            colourPass.valueOffset = 0.1
            tryVerify(function() { return grabImage(coloured).red(2, 0) !== 0x80 }, 3000, "re-run")
            check(1.5, 0, 0.85, 0.1)
            // V' clamps at 1 (glassBlurLight's values on a light colour).
            colourPass.saturationMultiplier = 1.4
            colourPass.valueMultiplier = 1.6
            colourPass.valueOffset = 0.35
            tryVerify(function() { return grabImage(coloured).red(0, 0) === 255 }, 3000, "V' = 1")
            check(1.4, 0, 1.6, 0.35)
            colourPass.saturationMultiplier = 1.5
            colourPass.valueMultiplier = 1
            colourPass.valueOffset = 0
        }

        function test_filters_singleton() {
            compare(Filters.filterNames, ["glassBlur", "glassBlurDark", "glassBlurLight"])
            var K = Private.KernelPrivate
            // The table of section 9 B17 Q6.
            var table = [
                { f: Filters.glassBlur, size: 256, dev: 5, rep: 2, sm: 1.5, vm: 1, vo: 0 },
                { f: Filters.glassBlurDark, size: 192, dev: 4.25, rep: 3, sm: 1.4, vm: 0.85, vo: 0 },
                { f: Filters.glassBlurLight, size: 128, dev: 4, rep: 4, sm: 1.4, vm: 1.6, vo: 0.35 }]
            for (var i = 0; i < table.length; ++i) {
                var t = table[i], f = t.f
                verify(f, Filters.filterNames[i])
                compare(f.size.width, t.size)
                compare(f.size.height, t.size)
                compare(f.sampleSize, K.SampleSize17)
                fuzzyCompare(f.deviation, t.dev, 1e-9)
                compare(f.repetitions, t.rep)
                fuzzyCompare(f.saturationMultiplier, t.sm, 1e-9)
                compare(f.saturationOffset, 0)
                fuzzyCompare(f.valueMultiplier, t.vm, 1e-9)
                fuzzyCompare(f.valueOffset, t.vo, 1e-9)
                // Children: Resize (Fit, no kernel, factor 8), colour, Repeat.
                compare(f.filters.length, 3)
                var resize = f.filters[0], colour = f.filters[1], rep = f.filters[2]
                compare(resize.fillMode, Fill.PreserveAspectFit)
                compare(resize.kernel.weightCount, 0, "the automatic kernel")
                compare(resize.maximumScaleFactor, 8)
                compare(colour.enabled, true, "values differ from the defaults")
                compare(rep.repetitions, t.rep)
                compare(rep.filters.length, 1)
                var w = rep.filters[0].kernel.weights, e = K.gaussian(K.SampleSize17, t.dev).weights
                // SampleSize17 = 17 texels = (17 + 1) / 2 = 9 weights.
                compare(w.length, 9)
                for (var k = 0; k < 9; ++k)
                    fuzzyCompare(w[k], e[k], 1e-7, Filters.filterNames[i] + " weight " + k)
            }
            // A default GlassBlur: the colour pass adds no pass.
            compare(defaultBlur.filters[1].enabled, false)
            compare(defaultBlur.size.width, 256)
            compare(defaultBlur.repetitions, 2)
            fuzzyCompare(defaultBlur.deviation, 5, 1e-9)
            defaultBlur.valueOffset = 0.1
            compare(defaultBlur.filters[1].enabled, true)
            defaultBlur.valueOffset = 0
        }

        function test_internal_types() {
            // Public names: GlassBlur, PlatformFilters and the Filters
            // singleton. GlassBlurDark, GlassBlurLight and CommonFilters are
            // internal to the module (spec section 9 B18 Q14, section 1 24/12
            // list): only its files name them.
            var pub = Qt.createQmlObject("import Sailfish.Silica.Background 1.0; GlassBlur {}", root, "public")
            verify(pub, "GlassBlur is public")
            pub.destroy()
            var internal = ["GlassBlurDark", "GlassBlurLight", "CommonFilters"]
            for (var i = 0; i < internal.length; ++i) {
                var threw = false
                try {
                    Qt.createQmlObject("import Sailfish.Silica.Background 1.0; " + internal[i] + " {}", root,
                                       "internal")
                } catch (e) {
                    threw = true
                }
                verify(threw, internal[i] + " is internal")
            }
            // CommonFilters' instances of them still carry their rows.
            compare(Filters.glassBlurDark.size.width, 192)
            compare(Filters.glassBlurLight.size.width, 128)
            fuzzyCompare(Filters.glassBlurLight.valueOffset, 0.35, 1e-9)
        }

        function test_glass_blur_sizes() {
            // 32 x 8 fitted into 256 / 128 squares; the Repeat's body counts
            // once in the implicit size.
            ready(blurredWallpaper)
            compare(blurredWallpaper.implicitWidth, 256)
            compare(blurredWallpaper.implicitHeight, 64)
            // Blurred: the step's edge is soft, the far ends keep their side.
            var img = grab(blurredWallpaper)
            verify(img.red(2, 2) < img.red(16, 2) && img.red(16, 2) < img.red(29, 2),
                   img.red(2, 2) + " " + img.red(16, 2) + " " + img.red(29, 2))
            blurredWallpaper.filters = [Filters.glassBlurLight]
            tryCompare(blurredWallpaper, "implicitWidth", 128)
            compare(blurredWallpaper.implicitHeight, 32)
            // Light: V' = min(1, 0.35 + 1.6 V): black lifts to 0.35, white stays 1.
            tryVerify(function() { return grabImage(blurredWallpaper).red(2, 2) > 60 }, 3000, "lifted")
            img = grab(blurredWallpaper)
            verify(Math.abs(img.red(2, 2) - 89) <= 3, "0.35 x 255: " + img.red(2, 2))
            compare(img.red(29, 2), 255)
            blurredWallpaper.filters = [Filters.glassBlur]
        }

        function test_kernel_value_equality() {
            // Writing an equal kernel (a re-evaluated gaussian) changes
            // nothing and re-runs nothing (spec B17 Q1).
            kernelSpy.clear()
            filterSpy.clear()
            blurFilter.kernel = Private.KernelPrivate.gaussian(Private.KernelPrivate.SampleSize9, 1.5)
            compare(kernelSpy.count, 0, "equal kernel: no kernelChanged")
            compare(filterSpy.count, 0, "equal kernel: no filterChanged")
            blurFilter.kernel = Private.KernelPrivate.gaussian(Private.KernelPrivate.SampleSize9, 1.6)
            compare(kernelSpy.count, 1)
            compare(filterSpy.count, 1)
            blurFilter.kernel = root.blurKernel
        }

        function test_repeat_exact_rounds() {
            // Exactly `repetitions` rounds, each from the size the previous
            // one produced: round 1 resizes 32 -> 16 and blurs; rounds 2, 3
            // resize 16 -> 16 (no kernel, no pass) and blur (spec B17 Q5).
            ready(repeatResize)
            ready(unrolled)
            compare(repeatResize.implicitWidth, 16, "one fold")
            compare(repeatResize.implicitHeight, 8)
            var a = grab(repeatResize), b = grab(unrolled)
            for (var x = 0; x < 16; ++x)
                compare(a.red(x, 4), b.red(x, 4), "x " + x)
        }

        function test_fill_modes() {
            ready(placed)
            // 32 x 8 fitted into 64 x 64: 64 x 16 at the top.
            placed.fillMode = Image.PreserveAspectFit
            placed.verticalAlignment = Image.AlignTop
            var img = grab(placed)
            verify(!empty(img, 40, 8))
            verify(empty(img, 40, 30), "below the fitted picture: empty")
            compare(img.red(20, 8), 0)
            compare(img.red(44, 8), 255)
            // Pad: natural size, bottom right.
            placed.fillMode = Image.Pad
            placed.verticalAlignment = Image.AlignBottom
            placed.horizontalAlignment = Image.AlignRight
            img = grab(placed)
            verify(empty(img, 31, 60), "left of the picture")
            verify(!empty(img, 32, 60))
            compare(img.blue(40, 60), 0, "black")
            compare(img.red(50, 60), 255)
            verify(empty(img, 40, 55), "above it")
            // Tile, centred: the origin shifts by (1 - 2) / 2 tiles, so the
            // item starts in the middle of a tile (white), then black.
            placed.fillMode = Image.TileHorizontally
            placed.horizontalAlignment = Image.AlignHCenter
            placed.verticalAlignment = Image.AlignVCenter
            img = grab(placed)
            compare(img.red(8, 32), 255, "tile, half way")
            compare(img.red(24, 32), 0)
            compare(img.red(40, 32), 255)
            compare(img.red(56, 32), 0)
            verify(!empty(img, 56, 2), "stretched in y")
            placed.horizontalAlignment = Image.AlignLeft
            img = grab(placed)
            compare(img.red(8, 32), 0, "tile from the left")
            compare(img.red(24, 32), 255)
            compare(img.red(40, 32), 0)
            placed.fillMode = Image.Stretch
            placed.horizontalAlignment = Image.AlignHCenter
        }

        // --- Live sources (spec 24/12, "FilteredImage over a live item") ---

        // The software scene graph reads no item's texture (Keel reads an
        // Image source item's url there): these run as keel_silica_filters_gl.
        function gpuOnly() {
            if (GraphicsInfo.api === GraphicsInfo.Software)
                skip("the software scene graph reads no item texture")
        }

        // The blurred step with its edge at `edge` (16: the image's).
        function checkEdge(img, edge, from, to, what) {
            var w = root.blurKernel.weights
            for (var x = from; x <= to; ++x) {
                var expected = Math.round(255 * stepBlur(w, x + 16 - edge))
                var got = img.red(x, 4)
                verify(Math.abs(got - expected) <= 2, what + ", x " + x + ": " + got + " vs " + expected)
            }
        }

        function test_live_implicit_size() {
            // A ShaderEffectSource has implicit size 0 x 0; a FilteredImage's
            // implicit size comes only from its source item's, so it is 0 x 0
            // (not the (-1, -1) of no source), with any filters.
            compare(sesStrict.implicitWidth, 0)
            tryCompare(liveBlur, "implicitWidth", 0)
            compare(liveBlur.implicitHeight, 0)
            tryCompare(glassLight, "implicitWidth", 0)
            compare(glassLight.implicitHeight, 0, "a Resize's size rule on 0 x 0")
        }

        function test_live_source_same_frame() {
            // FilteredImage { sourceItem: ShaderEffectSource }: the input is
            // the source texture (32 x 8 here), whatever the implicit size.
            gpuOnly()
            tryVerify(function() { return !empty(grabImage(liveBlur), 16, 4) }, 5000,
                      "drawn over a ShaderEffectSource")
            checkEdge(grab(liveBlur), 16, 10, 21, "edge at 16")
            // A new picture of the source: the filters run in the frame that
            // shows it (one frame, no wait).
            liveMover.x = 8
            checkEdge(grabImage(liveBlur), 8, 4, 13, "the same frame, edge at 8")
            liveMover.x = 16
            tryVerify(function() { return grabImage(liveBlur).red(12, 4) < 64 }, 3000, "edge back at 16")
        }

        function test_live_layer_same_frame() {
            // An item layer: Keel's old queued re-run showed the last result
            // in the frame of the change.
            gpuOnly()
            compare(layerBlur.implicitWidth, 32, "the layer item's implicit size")
            tryVerify(function() { return !empty(grabImage(layerBlur), 16, 4) }, 5000, "drawn over a layer")
            checkEdge(grab(layerBlur), 16, 10, 21, "edge at 16")
            layerMover.x = 8
            checkEdge(grabImage(layerBlur), 8, 4, 13, "the same frame, edge at 8")
            layerMover.x = 16
            tryVerify(function() { return grabImage(layerBlur).red(12, 4) < 64 }, 3000, "edge back at 16")
        }

        function test_live_hidden_draws_nothing() {
            // Hidden with its source's report unread, it asked for a frame
            // after each frame: the window drew at the screen's rate for ever.
            gpuOnly()
            tryVerify(function() { return !empty(grabImage(hiddenBlur), 16, 4) }, 5000, "drawn once")
            hiddenBlur.visible = false
            liveMover.x = 8
            wait(300)
            frames.clear()
            wait(500)
            verify(frames.count < 5, frames.count + " frames in 0.5 s with nothing to draw")
            liveMover.x = 16
            hiddenBlur.visible = true
            tryVerify(function() { return !empty(grabImage(hiddenBlur), 16, 4) }, 3000, "drawn again")
        }

        function test_live_zero_size_provides_texture() {
            // A zero-sized, visible FilteredImage draws nothing itself but
            // still runs and is a texture source (Lipstick's BlurSource).
            gpuOnly()
            compare(zeroBlur.width, 0)
            compare(zeroBlur.height, 0)
            verify(zeroBlur.visible)
            tryVerify(function() { return !empty(grabImage(chained), 20, 4) }, 5000, "its result reaches a consumer")
            checkEdge(grab(chained), 16, 10, 21, "the zero-sized one's blur")
            // It follows its live source too.
            liveMover.x = 8
            tryVerify(function() { return grabImage(chained).red(12, 4) > 191 }, 3000, "re-run on a new picture")
            liveMover.x = 16
            tryVerify(function() { return grabImage(chained).red(12, 4) < 64 }, 3000, "edge back at 16")
        }

        function test_live_input_is_texture_size() {
            // GlassBlurLight over a 32 x 8 capture: Fit 128 = a 128 x 32
            // result, drawn at its size (Pad, top left) by the consumer.
            gpuOnly()
            tryVerify(function() { return !empty(grabImage(padded), 2, 2) }, 5000, "drawn")
            var img = grab(padded)
            verify(!empty(img, 2, 30), "inside the 128 x 32 result (left)")
            verify(!empty(img, 126, 30), "inside the 128 x 32 result (right)")
            verify(empty(img, 131, 10), "right of it: nothing")
            verify(empty(img, 60, 35), "below it: nothing")
            // Light: V' = min(1, 0.35 + 1.6 V) on the step's black side.
            verify(Math.abs(img.red(2, 16) - 89) <= 3, "0.35 x 255: " + img.red(2, 16))
        }

        function test_live_source_orientation() {
            // The source's top row stays at the top through the passes.
            gpuOnly()
            tryVerify(function() { return !empty(grabImage(liveOrient), 8, 8) }, 5000, "drawn")
            var img = grab(liveOrient)
            verify(img.red(8, 1) > 250 && img.green(8, 1) < 5, "top red: " + img.red(8, 1) + " " + img.green(8, 1))
            verify(img.green(8, 14) > 250 && img.red(8, 14) < 5,
                   "bottom green: " + img.red(8, 14) + " " + img.green(8, 14))
        }
    }
}
