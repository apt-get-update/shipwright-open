// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ZoomableFlickable (Sailfish.Silica.private): fitted zoom and sizes,
// zoomIn(), the pinch, zoomOut() and resetZoom(), and which drags it leaves
// to what is around it.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600

    // The page stack a page's flickable is linked to.
    property QtObject pageStack: QtObject {
        property bool _noGrabbing
        property bool dragInProgress
        property int grabs
        function _grabMouse() { ++grabs }
    }

    Component {
        id: component
        ZoomableFlickable {
            property alias content: content
            width: 400
            height: 600
            implicitContentWidth: 800
            implicitContentHeight: 600
            Item { id: content; anchors.fill: parent }
        }
    }
    Component {
        id: linkedComponent
        ZoomableFlickable {
            property Item page: root
            width: 400
            height: 600
            implicitContentWidth: 800
            implicitContentHeight: 600
        }
    }
    // Inside a view that pages sideways, as in an image viewer.
    Component {
        id: pagerComponent
        Flickable {
            property alias view: view
            width: 400
            height: 600
            contentWidth: 1200
            ZoomableFlickable {
                id: view
                width: 400
                height: 600
                implicitContentWidth: 800
                implicitContentHeight: 600
            }
        }
    }

    SignalSpy { id: aboutSpy; signalName: "aboutToZoom" }
    SignalSpy { id: finishedSpy; signalName: "zoomFinished" }

    TestCase {
        name: "MissingZoomableFlickable"
        when: windowShown

        function init() {
            failOnWarning(/.?/)
            root.pageStack._noGrabbing = false
            root.pageStack.dragInProgress = false
            root.pageStack.grabs = 0
        }

        function create(properties) {
            var view = createTemporaryObject(component, root, properties)
            verify(view)
            aboutSpy.target = view
            finishedSpy.target = view
            aboutSpy.clear()
            finishedSpy.clear()
            return view
        }
        // The content item: the written children's parent.
        function area(view) {
            return view.content.parent
        }

        function test_defaults() {
            var view = createTemporaryQmlObject("import Sailfish.Silica.private 1.0; "
                                                + "ZoomableFlickable { width: 400; height: 600 }", root)
            verify(view)
            compare(view.zoomed, false)
            compare(view.zoomEnabled, true)
            compare(view.viewMoving, false)
            compare(view.maximumZoom, 2.5)
            compare(view.zoom, 1)
            compare(view.minimumZoom, 1)
            compare(view.contentRotation, 0)
            compare(view.transpose, false)
            compare(view.fit, Qt.Horizontal)
            compare(view.implicitContentWidth, 400)
            compare(view.implicitContentHeight, 600)
            compare(view.contentWidth, 400)
            compare(view.contentHeight, 600)
            compare(view.pressDelay, 0)
            compare(view.flickableDirection, Flickable.HorizontalAndVerticalFlick)
            compare(view.interactive, false)
            verify(view._dragDetector)
            compare(view._dragDetector.flickable, view)
        }

        function test_fitted() {
            var view = create({})
            compare(view.implicitFittedZoom, 0.5)
            compare(view.zoom, 0.5)
            compare(area(view).width, 400)
            compare(area(view).height, 300)
            // At least the view's size, with the content in the middle.
            compare(view.contentWidth, 400)
            compare(view.contentHeight, 600)
            compare(area(view).y, 150)

            // A small picture is enlarged, up to maximumZoom.
            view.implicitContentWidth = 40
            view.implicitContentHeight = 30
            compare(view.zoom, 2.5)
            compare(area(view).width, 100)
            compare(area(view).x, 150)

            // Not known yet.
            view.implicitContentWidth = 0
            compare(view.zoom, 1)

            // Whole pixels, rounded up.
            view.implicitContentWidth = 3000
            view.implicitContentHeight = 1000
            compare(area(view).width, 400)
            compare(area(view).height, 134)
        }

        function test_rotation() {
            var view = create({ "implicitContentHeight": 300 })
            view.contentRotation = 90
            compare(view.transpose, true)
            compare(view._implicitContentWidth, 300)
            compare(view._implicitContentHeight, 800)
            compare(view.zoom, 0.75)
            compare(area(view).rotation, 90)
            compare(area(view).width, 600)
            compare(area(view).height, 225)
            compare(view.contentWidth, 400)
            compare(view.contentHeight, 600)
            view.contentRotation = -180
            compare(view.transpose, false)
            compare(view.zoom, 0.5)
        }

        function test_zoom_in() {
            var view = create({})
            view.zoomIn(2, Qt.point(100, 300), Qt.point(100, 300))
            compare(aboutSpy.count, 1)
            compare(view.zoomed, true)
            compare(view.zoom, 1)
            compare(view.contentWidth, 800)
            compare(view.contentHeight, 600)
            // The point under the fingers stays: 100 of 400 is 200 of 800.
            compare(view.contentX, 100)
            compare(view.contentY, 0)
            compare(view.interactive, true)

            // The fingers move: the content goes along.
            view.zoomIn(1, Qt.point(190, 300), Qt.point(200, 300))
            compare(view.zoom, 1)
            compare(view.contentX, 110)

            view.zoomIn(100, Qt.point(200, 300), Qt.point(200, 300))
            compare(view.zoom, 2.5)

            // The link to fittedZoom is off.
            view.implicitContentWidth = 1000
            compare(view.fittedZoom, 0.4)
            compare(view.zoom, 2.5)

            // Below the minimum: only the zoom changes.
            view.contentX = 50
            view.zoomIn(0.01, Qt.point(0, 0), Qt.point(200, 300))
            compare(view.zoom, 0.4)
            compare(view.zoomed, true)
            compare(aboutSpy.count, 4)
        }

        function test_zoom_in_below_minimum_when_fitted() {
            var view = create({})
            view.zoomIn(0.5, Qt.point(200, 300), Qt.point(200, 300))
            compare(aboutSpy.count, 1)
            compare(view.zoomed, false)
            compare(view.zoom, 0.5)
            // Still linked.
            view.width = 200
            compare(view.zoom, 0.25)
        }

        function test_reset_zoom() {
            var view = create({})
            view.zoomIn(3, Qt.point(200, 300), Qt.point(200, 300))
            compare(view.zoomed, true)
            view.resetZoom()
            compare(view.zoomed, false)
            compare(view.zoom, 0.5)
            view.width = 200
            compare(view.zoom, 0.25)
        }

        // The zoom stays what it is when `zoomed` is set; it does not go back
        // to an earlier one.
        function test_zoomed_keeps_the_zoom() {
            var view = create({})
            view.zoomIn(2, Qt.point(200, 300), Qt.point(200, 300))
            compare(view.zoom, 1)
            view.resetZoom()
            compare(view.zoom, 0.5)
            view.width = 200
            compare(view.zoom, 0.25)
            view.zoomed = true
            compare(view.zoom, 0.25)
            view.width = 400
            compare(view.fittedZoom, 0.5)
            compare(view.zoom, 0.25)
        }

        function test_zoom_out() {
            var view = create({})
            view.zoomIn(4, Qt.point(200, 300), Qt.point(200, 300))
            verify(view.contentX > 0)
            view.zoomOut()
            compare(view.zoomed, true)
            compare(view.enabled, false)
            tryVerify(function() { return view.zoom < 1.9 && view.zoom > 0.5 })
            tryCompare(view, "zoomed", false)
            compare(view.enabled, true)
            compare(view.zoom, 0.5)
            compare(view.contentX, 0)
            compare(view.contentY, 0)
            compare(aboutSpy.count, 1)
            compare(finishedSpy.count, 0)
        }

        function test_interactive_with_margins_data() {
            return [ { "tag": "topMargin" }, { "tag": "bottomMargin" }, { "tag": "leftMargin" }, { "tag": "rightMargin" } ]
        }
        function test_interactive_with_margins(data) {
            var view = create({})
            compare(view.interactive, false)
            view[data.tag] = 10
            compare(view.interactive, true)
        }

        // Two fingers, one above the other, going apart around `centre`.
        function pinch(view, centre, from, to) {
            var touch = touchEvent(root)
            touch.press(0, root, centre.x, centre.y - from).commit()
            touch.stationary(0).press(1, root, centre.x, centre.y + from).commit()
            for (var i = 1; i <= 20; ++i) {
                var d = from + (to - from) * i / 20
                touch.move(0, root, centre.x, centre.y - d).move(1, root, centre.x, centre.y + d).commit()
                wait(20)
            }
            touch.release(0, root, centre.x, centre.y - to).release(1, root, centre.x, centre.y + to).commit()
        }

        function test_pinch() {
            var view = create({})
            var centre = Qt.point(150, 300)
            var before = area(view).mapFromItem(root, centre.x, centre.y)
            before = Qt.point(before.x / area(view).width, before.y / area(view).height)
            pinch(view, centre, 40, 160)
            compare(view.zoomed, true)
            verify(view.zoom > 1, "zoom " + view.zoom)
            verify(aboutSpy.count > 5)
            compare(finishedSpy.count, 1)
            // What was between the fingers still is.
            var after = area(view).mapFromItem(root, centre.x, centre.y)
            fuzzyCompare(after.x / area(view).width, before.x, 0.02)
            fuzzyCompare(after.y / area(view).height, before.y, 0.02)

            // Back below the fitted size. Each step counts from the one
            // before, so it takes the fingers further than the way in.
            pinch(view, centre, 160, 20)
            verify(view.zoom < 1.5)
            pinch(view, centre, 160, 20)
            compare(view.zoom, 0.5)
            tryCompare(view, "contentX", 0)
            compare(finishedSpy.count, 3)
        }

        function test_no_pinch_data() {
            return [ { "tag": "zoomEnabled", "value": false }, { "tag": "viewMoving", "value": true },
                     { "tag": "minimumZoom", "value": 2.5 }, { "tag": "implicitContentWidth", "value": 0 } ]
        }
        function test_no_pinch(data) {
            var view = create({})
            view[data.tag] = data.value
            pinch(view, Qt.point(200, 300), 40, 160)
            compare(aboutSpy.count, 0)
            compare(view.zoomed, false)
        }

        function drag(from, to) {
            var touch = touchEvent(root)
            touch.press(0, root, from, 300).commit()
            for (var i = 1; i <= 15; ++i) {
                touch.move(0, root, from + (to - from) * i / 15, 300).commit()
                wait(20)
            }
            return touch
        }

        // At the fitted zoom, and against an edge when zoomed, the pager
        // gets the swipe; else the content scrolls.
        function test_swipe_goes_to_the_pager_data() {
            return [ { "tag": "fitted", "zoomed": false, "contentX": 0, "pager": true },
                     { "tag": "zoomed, at the end", "zoomed": true, "contentX": 400, "pager": true },
                     { "tag": "zoomed, in the middle", "zoomed": true, "contentX": 200, "pager": false } ]
        }
        function test_swipe_goes_to_the_pager(data) {
            var pager = createTemporaryObject(pagerComponent, root)
            verify(pager)
            var view = pager.view
            if (data.zoomed) {
                view.zoomIn(2, Qt.point(200, 300), Qt.point(200, 300))
                compare(view.contentWidth, 800)
                view.contentX = data.contentX
            }
            var touch = drag(300, 60)
            if (data.pager) {
                verify(pager.contentX > 50, "the pager moves: " + pager.contentX)
                compare(view.contentX, data.contentX)
            } else {
                compare(pager.contentX, 0)
                verify(view.contentX > data.contentX + 50, "the content moves: " + view.contentX)
            }
            touch.release(0, root, 60, 300).commit()
        }

        function test_view_moving_resets_the_detector() {
            var view = create({})
            view.zoomIn(2, Qt.point(0, 300), Qt.point(0, 300))
            compare(view.contentX, 0)
            view.viewMoving = true
            mousePress(root, 100, 300)
            mouseMove(root, 300, 300)
            compare(view._dragDetector.horizontalDragUnused, true)
            compare(view.interactive, false)
            view.viewMoving = false
            compare(view._dragDetector.horizontalDragUnused, false)
            compare(view.interactive, true)
            mouseRelease(root, 300, 300)
        }

        function test_page_stack() {
            var stack = root.pageStack
            var view = linkedComponent.createObject(root)
            verify(view)
            compare(stack._noGrabbing, false)
            mousePress(root, 100, 300)
            mouseMove(root, 300, 300)
            compare(stack._noGrabbing, true)
            compare(stack.grabs, 0)
            stack.dragInProgress = true
            compare(stack.grabs, 1)
            stack.dragInProgress = false
            compare(stack.grabs, 1)

            // Hidden, it leaves the value alone until it goes away.
            view.visible = false
            stack._noGrabbing = true
            mouseRelease(root, 300, 300)
            compare(stack._noGrabbing, true)
            view.destroy()
            tryCompare(stack, "_noGrabbing", false)
        }

        function test_no_page_no_link() {
            var view = create({})
            mousePress(root, 100, 300)
            mouseMove(root, 300, 300)
            compare(view._dragDetector.horizontalDragUnused, true)
            compare(root.pageStack._noGrabbing, false)
            mouseRelease(root, 300, 300)
        }

        function test_scroll_decorator() {
            var view = create({})
            verify(view.scrollDecoratorColor !== undefined)
            view.scrollDecoratorColor = "red"
            compare(view.scrollDecoratorColor, "#ff0000")
        }
    }
}
