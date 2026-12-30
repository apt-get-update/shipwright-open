// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Direct mode: an app that sets no cover gets Silica's default cover, one
// that sets its own gets only that, one that sets null gets none; a cover
// set later takes the place of the one shown. What Lipstick is told of it.
import QtQuick
import QtQuick.Window
import QtTest
import Keel 1.0
import Sailfish.Silica 1.0

TestCase {
    id: test
    name: "AppWindowCover"
    when: windowShown
    width: 200
    height: 300

    Component { id: unsetComponent; ApplicationWindow { } }
    Component { id: fileComponent; ApplicationWindow { cover: Qt.resolvedUrl("cover/OwnCover.qml") } }
    Component { id: nullComponent; ApplicationWindow { cover: null } }
    Component { id: undefinedComponent; ApplicationWindow { cover: undefined } }
    Component { id: emptyComponent; ApplicationWindow { cover: "" } }
    Component {
        id: inlineComponent
        ApplicationWindow { cover: Component { Cover { objectName: "inlineCover" } } }
    }
    Component { id: lateComponent; Cover { objectName: "lateCover" } }
    Cover { id: instance; objectName: "instanceCover"; visible: false }

    property ApplicationWindow app

    function init() {
        failOnWarning(/.?/)
    }

    function start(component) {
        app = createTemporaryObject(component, test, { width: test.width, height: test.height })
        verify(app)
        app._coverWanted = true
        return app
    }

    function cleanup() {
        app = null
    }

    function appProp(name) {
        return Shell.lipstickProperty(test.Window.window, name)
    }

    function coverProp(name) {
        return Shell.lipstickProperty(app._coverWindow, name)
    }

    // The texts of the labels in `item`.
    function texts(item) {
        var found = item.text !== undefined && item.font !== undefined ? [item.text] : []
        for (var i = 0; i < item.children.length; ++i)
            found = found.concat(texts(item.children[i]))
        return found
    }

    function test_default() {
        start(unsetComponent)
        compare(app._haveCoverHint, true)
        compare(appProp("SAILFISH_HAVE_COVER"), true)
        tryVerify(function() { return app._coverWindow && app._coverItem }, 1000)
        compare(app._coverItem.parent, app._coverWindow.contentItem)
        compare(texts(app._coverItem), ["Default cover"])
        compare(coverProp("CATEGORY"), "cover")
        compare(coverProp("TRANSPARENT"), true)
        compare(appProp("SAILFISH_COVER_WINDOW"), "__winref:" + coverProp("WINID"))
        compare(app._coverItem.width, Theme.coverSizeLarge.width)
    }

    // Not made before it is wanted: the app's first frame comes first.
    function test_defaultWaits() {
        app = createTemporaryObject(unsetComponent, test, { width: test.width, height: test.height })
        compare(app._coverItem, null)
        verify(!app._coverWindow)
    }

    function test_own_data() {
        return [
            { tag: "file", component: fileComponent, name: "ownCover", texts: ["Own cover"], transparent: true },
            { tag: "component", component: inlineComponent, name: "inlineCover", texts: [], transparent: false }
        ]
    }
    function test_own(data) {
        start(data.component)
        compare(appProp("SAILFISH_HAVE_COVER"), true)
        tryVerify(function() { return app._coverWindow && app._coverItem }, 1000)
        compare(app._coverItem.objectName, data.name)
        // Only the app's own cover is in the window.
        compare(app._coverWindow.contentItem.children.length, 1)
        compare(texts(app._coverWindow.contentItem), data.texts)
        compare(coverProp("TRANSPARENT"), data.transparent)
    }

    function test_none_data() {
        return [
            { tag: "null", component: nullComponent },
            { tag: "undefined", component: undefinedComponent },
            { tag: "empty", component: emptyComponent }
        ]
    }
    function test_none(data) {
        start(data.component)
        compare(app._haveCoverHint, false)
        compare(appProp("SAILFISH_HAVE_COVER"), false)
        wait(50)
        verify(!app._coverWindow)
        compare(app._coverItem, null)
    }

    function test_setLater() {
        start(unsetComponent)
        tryVerify(function() { return app._coverWindow && app._coverItem }, 1000)
        var win = app._coverWindow
        app.cover = lateComponent
        compare(app._coverWindow, win)
        compare(app._coverItem.objectName, "lateCover")
        compare(coverProp("TRANSPARENT"), false)
        // The default one is gone.
        tryCompare(win.contentItem.children, "length", 1)
        // The app's own item: shown, then hidden and kept.
        app.cover = instance
        compare(app._coverItem, instance)
        compare(instance.parent, win.contentItem)
        compare(instance.visible, true)
        app.cover = lateComponent
        compare(app._coverItem.objectName, "lateCover")
        compare(instance.parent, null)
        tryCompare(win.contentItem.children, "length", 1)
        // None: the window goes too, and Lipstick is told.
        app.cover = null
        tryVerify(function() { return !app._coverWindow }, 1000)
        compare(app._coverItem, null)
        compare(appProp("SAILFISH_HAVE_COVER"), false)
        app.cover = lateComponent
        tryVerify(function() { return app._coverWindow && app._coverItem }, 1000)
        compare(app._coverItem.objectName, "lateCover")
    }

    function test_transparentFollows() {
        start(inlineComponent)
        tryVerify(function() { return app._coverWindow && app._coverItem }, 1000)
        compare(coverProp("TRANSPARENT"), false)
        app._coverItem.transparent = true
        compare(coverProp("TRANSPARENT"), true)
        app._coverItem.transparent = false
        compare(coverProp("TRANSPARENT"), false)
    }
}
