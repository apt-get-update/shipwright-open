// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader.error(errorString): a handler reads the argument by its name,
// as PageStack.qml's does, so a page that cannot be made leaves its error
// page and says why.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

ApplicationWindow {
    id: window

    initialPage: Component { Page { } }

    Component {
        id: notAnItem
        QtObject { }
    }

    Component {
        id: loaderComponent
        Private.AnimatedLoader {
            property string got
            onError: got = errorString
        }
    }

    TestCase {
        name: "ApiLoaderError"
        when: windowShown

        function init() { failOnWarning(/ReferenceError|TypeError/) }

        function test_name() {
            var loader = createTemporaryObject(loaderComponent, window.contentItem)
            verify(loader)
            loader.source = notAnItem
            tryVerify(function() { return loader.got !== "" })
        }

        function test_pageStack() {
            tryCompare(window.pageStack, "depth", 1)
            tryCompare(window.pageStack, "busy", false)
            window.pageStack.push(Qt.resolvedUrl("data/NoSuchPage.qml"), {}, PageStackAction.Immediate)
            tryCompare(window.pageStack, "depth", 2)
            verify(window.pageStack.currentPage)
        }
    }
}
