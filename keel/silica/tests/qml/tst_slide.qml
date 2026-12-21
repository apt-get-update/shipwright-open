// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Slide (Sailfish.Silica.private): a page's slide state, as an attached
// object; its Flow and Direction enums; the read-only views of `_view` and
// `_offset`; the writable flags and neighbours and their signals; the
// remove and cleanup signals; not creatable.
import QtQuick
import QtTest
import Sailfish.Silica.private 1.0

Item {
    id: root
    width: 400
    height: 600

    SlideableBase { id: view }
    Item { id: page }
    Component { id: itemComponent; Item {} }
    Item { id: other }

    SignalSpy { id: spy }

    TestCase {
        name: "Slide"

        function test_enums() {
            compare(Slide.LeftToRight, 0)
            compare(Slide.RightToLeft, 180)
            compare(Slide.TopToBottom, 90)
            compare(Slide.BottomToTop, 270)
            compare(Slide.NoDirection, 0)
            compare(Slide.Forward, 1)
            compare(Slide.Backward, -1)
        }

        function test_not_creatable() {
            var obj = null
            try {
                obj = Qt.createQmlObject("import Sailfish.Silica.private 1.0; Slide {}", root)
            } catch (e) {
            }
            compare(obj, null)
        }

        function fresh() {
            var item = createTemporaryObject(itemComponent, root)
            verify(item)
            return item
        }

        // Defaults: isFirst, isLast and inCache true; `_object` is the Slide.
        function test_attached_defaults() {
            var s = fresh().Slide
            verify(s)
            compare(s._object, s)
            compare(s.view, null)
            compare(s.backward, null)
            compare(s.forward, null)
            compare(s.offset, 0)
            compare(s.isCurrent, false)
            compare(s.isExposed, false)
            compare(s.isFirst, true)
            compare(s.isLast, true)
            compare(s.inCache, true)
            compare(s.keepAlive, false)
        }

        // `view` and `offset` are read-only views of `_view` and `_offset`.
        function test_private_backing_fields() {
            var s = fresh().Slide
            spy.target = null; spy.signalName = "viewChanged"; spy.target = s; spy.clear()
            s._view = view
            compare(s.view, view)
            compare(spy.count, 1)
            s._view = view
            compare(spy.count, 1, "no signal without a change")

            spy.target = null; spy.signalName = "offsetChanged"; spy.target = s; spy.clear()
            s._offset = 42.5
            compare(s.offset, 42.5)
            compare(spy.count, 1)

            var threw = false
            try { s.offset = 3 } catch (e) { threw = true }
            verify(threw, "offset is read-only")
            compare(s.offset, 42.5)
            threw = false
            try { s.isCurrent = true } catch (e) { threw = true }
            verify(threw, "isCurrent is read-only")
        }

        function test_writable_flags_and_neighbours() {
            var s = fresh().Slide
            var cases = [["backward", other, "backwardItemChanged"],
                         ["forward", other, "forwardItemChanged"],
                         ["isFirst", true, "firstItemChanged"],
                         ["isLast", true, "lastItemChanged"],
                         ["keepAlive", true, "keepAliveChanged"]]
            for (var i = 0; i < cases.length; ++i) {
                s.isFirst = false; s.isLast = false
                spy.target = null; spy.signalName = cases[i][2]; spy.target = s; spy.clear()
                s[cases[i][0]] = cases[i][1]
                compare(s[cases[i][0]], cases[i][1], cases[i][0])
                compare(spy.count, 1, cases[i][2])
                s[cases[i][0]] = cases[i][1]
                compare(spy.count, 1, cases[i][2] + " only on a change")
            }
        }

        // Until written, isFirst follows "no backward" and isLast "no
        // forward", changed before the neighbour's own signal.
        function test_neighbours_derive_first_and_last() {
            var s = fresh().Slide
            var order = []
            var log = function(name) { return function() { order.push(name) } }
            var f1 = log("first"), f2 = log("backward"), f3 = log("last"), f4 = log("forward")
            s.firstItemChanged.connect(f1)
            s.backwardItemChanged.connect(f2)
            s.lastItemChanged.connect(f3)
            s.forwardItemChanged.connect(f4)
            s.backward = other
            compare(s.isFirst, false)
            s.forward = other
            compare(s.isLast, false)
            compare(order, ["first", "backward", "last", "forward"])
            s.backward = null
            compare(s.isFirst, true)
            // A write pins it.
            s.isFirst = false
            s.backward = other
            s.backward = null
            compare(s.isFirst, false, "pinned by the write")
            s.forward = null
            compare(s.isLast, true, "isLast still derived")
            s.firstItemChanged.disconnect(f1)
            s.backwardItemChanged.disconnect(f2)
            s.lastItemChanged.disconnect(f3)
            s.forwardItemChanged.disconnect(f4)
        }

        // remove, cleanup and transitionItemChanged are signals, for the
        // view to ask the QML.
        function test_request_signals() {
            var s = page.Slide
            var names = ["remove", "cleanup", "transitionItemChanged"]
            for (var i = 0; i < names.length; ++i) {
                spy.target = null; spy.signalName = names[i]; spy.target = s; spy.clear()
                verify(spy.valid, names[i])
                s[names[i]]()
                compare(spy.count, 1, names[i])
            }
        }
    }
}
