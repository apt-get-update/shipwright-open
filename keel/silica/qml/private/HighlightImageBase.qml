// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// HighlightImageBase (Sailfish.Silica.private): the base of Silica's BSD
// Icon.qml and HighlightImage.qml (names inferred from them). The image, its
// `palette`, `highlighted`, `color`, `highlightColor`, `colorWeight`,
// `monochromeWeight` and Silica's tint blend are native
// (plugin/cpp/private/highlightimage.h): tinted while highlighted (in
// highlightColor) or once color is set (in color; undefined resets it).
// As in Silica it has no ambience logic: in a light ambience the theme image
// provider itself draws monochrome theme icons in the primary colour
// (plugin/cpp/themeimageprovider.h).
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

SilicaHighlightImage {
    id: image

    // Qt 6 resolves a relative source against this file; resolve it against
    // the app's file that set it (Keel's own).
    onSourceChanged: KeelUrlResolver.fixSourceForControl(image)
}
