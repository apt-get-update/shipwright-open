// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The "silica-square" image provider of Sailfish.Silica.Background, against
// design/silica-spec/6-background-gpu.adoc, section 8 (B15 corrections): the
// id is a file URL, percent-encoded or not; the centred square of side
// min(width, height) of the picture, with its EXIF orientation, limited by
// the requested width and height, reported as side x side; no image for a
// bare path or a URL that is not a file. Pictures: data/make-square.py.
import QtQuick
import QtTest
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 100
    height: 100

    TestCase {
        id: test
        name: "SilicaSquare"
        when: windowShown

        Component {
            id: imageComponent
            Image {
                asynchronous: false
                cache: false
                smooth: false
            }
        }

        function fileUrl(name) {
            return Qt.resolvedUrl("data/" + name).toString()
        }
        function localPath(name) {
            return decodeURIComponent(fileUrl(name).replace(/^file:\/\//, ""))
        }

        function squareImage(id, props) {
            var p = props || {}
            p.source = "image://silica-square/" + id
            var image = createTemporaryObject(imageComponent, root, p)
            verify(image)
            tryVerify(function() { return image.status !== Image.Loading && image.status !== Image.Null })
            return image
        }

        function test_crop_wide() {
            var image = squareImage(encodeURIComponent(fileUrl("square-wide.png")))
            compare(image.status, Image.Ready)
            compare(image.sourceSize.width, 10)
            compare(image.sourceSize.height, 10)
            compare(image.implicitWidth, 10)
            compare(image.implicitHeight, 10)
            var grab = grabImage(image)
            // The middle third only: green at the edges too.
            for (var p of [[0, 0], [9, 0], [0, 9], [9, 9], [5, 5]]) {
                verify(grab.green(p[0], p[1]) > 200, "green at " + p)
                verify(grab.red(p[0], p[1]) < 50, "no red at " + p)
                verify(grab.blue(p[0], p[1]) < 50, "no blue at " + p)
            }
        }

        function test_crop_tall() {
            var image = squareImage(encodeURIComponent(fileUrl("square-tall.png")))
            compare(image.status, Image.Ready)
            compare(image.sourceSize, Qt.size(10, 10))
            var grab = grabImage(image)
            for (var p of [[0, 0], [9, 0], [0, 9], [9, 9]]) {
                verify(grab.green(p[0], p[1]) > 200, "green at " + p)
                verify(grab.red(p[0], p[1]) < 50 && grab.blue(p[0], p[1]) < 50, "only green at " + p)
            }
        }

        function test_requested_size_limits_side() {
            var both = squareImage(encodeURIComponent(fileUrl("square-wide.png")),
                                   { "sourceSize": Qt.size(4, 4) })
            compare(both.status, Image.Ready)
            compare(both.implicitWidth, 4)
            compare(both.implicitHeight, 4)
            // The smaller of the two requested sides; still a square.
            var narrow = squareImage(encodeURIComponent(fileUrl("square-wide.png")),
                                     { "sourceSize": Qt.size(6, 8) })
            compare(narrow.implicitWidth, 6)
            compare(narrow.implicitHeight, 6)
            var widthOnly = squareImage(encodeURIComponent(fileUrl("square-tall.png")),
                                        { "sourceSize.width": 5 })
            compare(widthOnly.implicitWidth, 5)
            compare(widthOnly.implicitHeight, 5)
            // Larger than the square: the square's own side.
            var large = squareImage(encodeURIComponent(fileUrl("square-wide.png")),
                                    { "sourceSize": Qt.size(50, 50) })
            compare(large.implicitWidth, 10)
            compare(large.implicitHeight, 10)
        }

        function test_exif_orientation() {
            // Stored 64 x 32 sideways (orientation 6): upright 32 x 64, the
            // square red above blue.
            var image = squareImage(encodeURIComponent(fileUrl("square-exif6.jpg")))
            compare(image.status, Image.Ready)
            compare(image.sourceSize, Qt.size(32, 32))
            var grab = grabImage(image)
            verify(grab.red(16, 4) > 200 && grab.blue(16, 4) < 60, "red at the top")
            verify(grab.blue(16, 27) > 200 && grab.red(16, 27) < 60, "blue at the bottom")
        }

        function test_file_url_not_encoded() {
            var image = squareImage(fileUrl("square-wide.png"))
            compare(image.status, Image.Ready)
            compare(image.sourceSize, Qt.size(10, 10))
        }

        function test_bare_path_gives_no_image() {
            ignoreWarning(/silica-square/)
            var image = squareImage(encodeURIComponent(localPath("square-wide.png")))
            compare(image.status, Image.Error)
        }

        function test_non_local_gives_no_image() {
            ignoreWarning(/silica-square/)
            var remote = squareImage(encodeURIComponent("http://localhost:1/square-wide.png"))
            compare(remote.status, Image.Error)
            ignoreWarning(/silica-square/)
            var resource = squareImage(encodeURIComponent("qrc:/qt/qml/Sailfish/Silica/ambience/glass-dither.png"))
            compare(resource.status, Image.Error)
        }
    }
}
