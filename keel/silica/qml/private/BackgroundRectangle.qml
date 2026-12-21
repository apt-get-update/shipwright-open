// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// BackgroundRectangle (Sailfish.Silica.private): a rectangle filled with a
// page background colour (Silica's BSD DialogHeader.qml, TabView.qml).
// Keel's stand-in. Its `color` defaults to transparent, as Silica's does
// (design/silica-spec/6-background-gpu.adoc, section 9): no band shows
// until a colour is set.
import QtQuick

Rectangle {
    color: "transparent"
}
