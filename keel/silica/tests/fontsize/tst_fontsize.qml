// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
// Theme.fontSize* at each Settings > Display > Text size, pixel ratio 1.5:
// stock Silica on a Jolla Phone (Sailfish OS 5.2.0.18).
import QtQuick 2.6
import QtTest 1.0
import Sailfish.Silica 1.0
import Keel 1.0

TestCase {
    name: "FontSize"

    function sizes() {
        return [Theme.fontSizeTiny, Theme.fontSizeExtraSmall, Theme.fontSizeSmall, Theme.fontSizeMedium,
                Theme.fontSizeLarge, Theme.fontSizeExtraLarge, Theme.fontSizeHuge]
    }

    function cleanup() {
        Ambience.applyForwarded("")
    }

    function test_default_category() {
        compare(Theme.pixelRatio, 1.5)
        compare(sizes(), [30, 36, 42, 48, 60, 76, 96])
    }

    function test_categories_data() {
        return [
            { tag: "normal", sizes: [30, 36, 42, 48, 60, 76, 96] },
            { tag: "large", sizes: [34, 40, 47, 54, 65, 80, 100] },
            { tag: "huge", sizes: [38, 45, 53, 60, 71, 85, 104] },
            { tag: "gigantic", sizes: [44, 52, 61, 70, 79, 93, 111] },
        ]
    }

    function test_categories(data) {
        Ambience.applyForwarded("/desktop/jolla/theme/font/sizeCategory='" + data.tag + "'\n")
        compare(sizes(), data.sizes)
    }

    // dconf sizeMultiplier replaces the category's factor: 1.12 is Large.
    function test_multiplier() {
        Ambience.applyForwarded("/desktop/jolla/theme/font/sizeCategory='gigantic'\n"
                                + "/desktop/jolla/theme/font/sizeMultiplier=1.12\n")
        compare(sizes(), [34, 40, 47, 54, 65, 80, 100])
    }

    // dconf sizeThreshold caps all seven sizes, in final pixels.
    function test_threshold() {
        Ambience.applyForwarded("/desktop/jolla/theme/font/sizeCategory='gigantic'\n"
                                + "/desktop/jolla/theme/font/sizeThreshold=60\n")
        compare(sizes(), [44, 52, 60, 60, 60, 60, 60])
    }
}
