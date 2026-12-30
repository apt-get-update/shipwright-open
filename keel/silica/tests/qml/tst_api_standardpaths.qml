// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// StandardPaths' QML import path, and a module name resolved under it.
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    TestCase {
        name: "ApiStandardPaths"

        function init() { failOnWarning(/.?/) }

        function test_importPath() {
            verify(StandardPaths.qmlImportPath !== undefined)
            compare(StandardPaths.qmlImportPath.charAt(0), "/")
            compare(StandardPaths.resolveImport("Sailfish.Silica"),
                    StandardPaths.qmlImportPath + "/Sailfish/Silica")
            compare(StandardPaths.resolveImport("QtQuick"), StandardPaths.qmlImportPath + "/QtQuick")
        }
    }
}
