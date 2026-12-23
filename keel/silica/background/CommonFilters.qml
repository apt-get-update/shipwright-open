// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// CommonFilters (Sailfish.Silica.Background, internal): the named wallpaper
// filters, from Keel's Silica spec (design/silica-spec/6-background-gpu.adoc,
// section 9, ANSWERED B17 Q6 and B18 Q14): `filterNames` and one filter per
// name; glassBlurDark / glassBlurLight are instances of the module's
// internal GlassBlurDark / GlassBlurLight types (which carry their rows).
//
// | Name           | Resize size   | Kernel       | sigma | Rep. | Sat. x | Value x | Value + |
// | glassBlur      | 256 x 256 Fit | SampleSize17 | 5     | 2    | 1.5    | 1       | 0       |
// | glassBlurDark  | 192 x 192 Fit | SampleSize17 | 4.25  | 3    | 1.4    | 0.85    | 0       |
// | glassBlurLight | 128 x 128 Fit | SampleSize17 | 4     | 4    | 1.4    | 1.6     | 0.35    |
//
// (saturationOffset 0 everywhere.) Filters.qml is the public singleton,
// through PlatformFilters.qml (a device may replace that one).
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

QtObject {
    readonly property var filterNames: ["glassBlur", "glassBlurDark", "glassBlurLight"]

    property GlassBlur glassBlur: GlassBlur {
        size: Qt.size(256, 256)
        sampleSize: SilicaPrivate.KernelPrivate.SampleSize17
        deviation: 5
        repetitions: 2
        saturationMultiplier: 1.5
        valueMultiplier: 1
        valueOffset: 0
    }

    property GlassBlur glassBlurDark: GlassBlurDark {}

    property GlassBlur glassBlurLight: GlassBlurLight {}
}
