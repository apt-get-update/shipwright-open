// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// RoundedWindowCorners (plugin/cpp/private/roundedwindowcorners.cpp): its
// API and the cut it makes, read back from the rendered scene and compared
// with the rule of the behaviour spec (6-background-gpu.adoc, section 7):
// coverage = smoothstep over the squared offset from the arc centre between
// (radius - 0.5)^2 and (radius + 0.5)^2 (0 inside the arc, 1 outside), and
// the window's pixels kept by 1 - coverage, colour and alpha alike. Run on
// the software scene graph and, under Xvfb, with OpenGL (the RHI material).
// A pixel's kept part is read as red x alpha (the content is opaque red):
// the same with and without an alpha channel in the grabbed window.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0  // the shaders are in its resources
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 400
    height: 300

    Rectangle {
        id: holder
        width: 200
        height: 120
        color: "red"
        Private.RoundedWindowCorners {
            id: cut
            anchors.fill: parent
            radius: 20
            corners: Private.RoundedWindowCorners.All
        }
    }

    Rectangle {
        id: plainHolder
        y: 150
        width: 80
        height: 80
        color: "red"
        Private.RoundedWindowCorners {
            id: plain
            anchors.fill: parent
        }
    }

    TestCase {
        name: "RoundedWindowCorners"
        when: windowShown

        function init() {
            cut.radius = 20
            cut.corners = Private.RoundedWindowCorners.All
        }

        function smoothstep(e0, e1, x) {
            var t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }
        // The part of pixel (px, py) the spec keeps, for an item of w x h
        // with radius r and corner flags `corners` (device pixel ratio 1).
        function kept(px, py, w, h, r, corners) {
            var x = px + 0.5, y = py + 0.5
            var left = x < r, right = x > w - r, top = y < r, bottom = y > h - r
            var flag = top && left ? 1 : top && right ? 2 : bottom && right ? 4 : bottom && left ? 8 : 0
            if (!(corners & flag))
                return 1
            var dx = left ? x - r : x - (w - r)
            var dy = top ? y - r : y - (h - r)
            var inner = Math.max(0, r - 0.5)
            return 1 - smoothstep(inner * inner, (r + 0.5) * (r + 0.5), dx * dx + dy * dy)
        }
        function keptAt(image, x, y) {
            var c = image.pixel(x, y)
            return c.r * c.a
        }
        // Every pixel of the four radius x radius squares against the rule.
        function compareCorners(image, w, h, r, corners) {
            var worst = 0, where = ""
            var soft = 0
            for (var py = 0; py < h; ++py) {
                for (var px = 0; px < w; ++px) {
                    if ((px >= r + 2 && px < w - r - 2) || (py >= r + 2 && py < h - r - 2))
                        continue
                    var expected = kept(px, py, w, h, r, corners)
                    var actual = keptAt(image, px, py)
                    if (actual > 0.05 && actual < 0.95)
                        ++soft
                    var e = Math.abs(actual - expected)
                    if (e > worst) {
                        worst = e
                        where = px + "," + py + ": " + actual.toFixed(3) + " vs " + expected.toFixed(3)
                    }
                }
            }
            verify(worst <= 3 / 255, "coverage as the spec's rule (worst " + where + ")")
            return soft
        }

        function test_api() {
            compare(Private.RoundedWindowCorners.None, 0)
            compare(Private.RoundedWindowCorners.TopLeft, 1)
            compare(Private.RoundedWindowCorners.TopRight, 2)
            compare(Private.RoundedWindowCorners.BottomRight, 4)
            compare(Private.RoundedWindowCorners.BottomLeft, 8)
            compare(Private.RoundedWindowCorners.All, 15)
            // Defaults radius 0, corners All (spec 7, ANSWERED Q3).
            compare(plain.radius, 0)
            compare(Number(plain.corners), 15)
            var radiusSpy = Qt.createQmlObject("import QtTest; SignalSpy { signalName: 'radiusChanged' }", plain)
            var cornersSpy = Qt.createQmlObject("import QtTest; SignalSpy { signalName: 'cornersChanged' }", plain)
            radiusSpy.target = plain
            cornersSpy.target = plain
            plain.radius = 12
            plain.radius = 12
            plain.corners = Private.RoundedWindowCorners.TopLeft | Private.RoundedWindowCorners.BottomLeft
            plain.corners = 9
            compare(radiusSpy.count, 1)
            compare(cornersSpy.count, 1)
            compare(Number(plain.corners), 9)
            plain.radius = 0
            plain.corners = Private.RoundedWindowCorners.All
        }

        function test_default_corners_cut_once_radius_set() {
            // With only a radius set, the default All cuts all four corners.
            var item = createTemporaryQmlObject(
                        "import QtQuick 2.6; import Sailfish.Silica.private 1.0; "
                        + "Rectangle { y: 150; x: 100; width: 80; height: 80; color: 'red'; "
                        + "RoundedWindowCorners { anchors.fill: parent; radius: 10 } }", root)
            waitForRendering(item)
            var image = grabImage(item)
            compare(keptAt(image, 0, 0), 0)
            compare(keptAt(image, 79, 0), 0)
            compare(keptAt(image, 79, 79), 0)
            compare(keptAt(image, 0, 79), 0)
            compare(keptAt(image, 40, 40), 1)
        }

        function test_all_corners_cut() {
            waitForRendering(holder)
            var image = grabImage(holder)
            compare(keptAt(image, 0, 0), 0, "the very corner is cut")
            compare(keptAt(image, 199, 0), 0)
            compare(keptAt(image, 199, 119), 0)
            compare(keptAt(image, 0, 119), 0)
            compare(keptAt(image, 19, 19), 1, "the arc centre is kept")
            compare(keptAt(image, 100, 0), 1, "edges between the corners are kept")
            compare(keptAt(image, 0, 60), 1)
            compare(keptAt(image, 100, 60), 1)
            verify(compareCorners(image, 200, 120, 20, 15) > 0, "a soft edge")
        }

        function test_selected_corners() {
            cut.corners = Private.RoundedWindowCorners.TopLeft | Private.RoundedWindowCorners.BottomRight
            waitForRendering(holder)
            var image = grabImage(holder)
            compare(keptAt(image, 0, 0), 0)
            compare(keptAt(image, 199, 119), 0)
            compare(keptAt(image, 199, 0), 1, "top right left square")
            compare(keptAt(image, 0, 119), 1, "bottom left left square")
            compareCorners(image, 200, 120, 20, 5)
        }

        function test_fractional_radius() {
            cut.radius = 7.5
            waitForRendering(holder)
            compareCorners(grabImage(holder), 200, 120, 7.5, 15)
        }

        function test_none_draws_nothing() {
            cut.corners = Private.RoundedWindowCorners.None
            waitForRendering(holder)
            var image = grabImage(holder)
            compare(keptAt(image, 0, 0), 1)
            compare(keptAt(image, 199, 119), 1)
            cut.corners = Private.RoundedWindowCorners.All
            cut.radius = 0
            waitForRendering(holder)
            image = grabImage(holder)
            compare(keptAt(image, 0, 0), 1)
            waitForRendering(plainHolder)
            compare(keptAt(grabImage(plainHolder), 0, 0), 1, "the defaults cut nothing")
        }
    }
}
