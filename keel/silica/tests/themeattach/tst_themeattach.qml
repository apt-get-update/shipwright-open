// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme finds Keel.Ambience when it is the first to need Keel: no document
// here imports Keel, and Keel is on the engine's import path only (-import,
// no QML_IMPORT_PATH: tests/CMakeLists.txt), as with an app's
// addImportPath(). In a directory of its own: a Theme made once keeps its
// ambience for the process. Run with KEEL_THEME_PIXEL_RATIO=1.5 and
// KEEL_THEME_HIGHLIGHT_COLOR=#00ff00 (theme.cpp attach()).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0

Item {
    TestCase {
        name: "ThemeAttach"

        function test_ambience_values() {
            compare(Theme.pixelRatio, 1.5, "the ambience's pixel ratio")
            compare(Theme.highlightColor, "#00ff00", "the ambience's highlight colour")
            compare(Theme.startDragDistance, 30)
        }
    }
}
