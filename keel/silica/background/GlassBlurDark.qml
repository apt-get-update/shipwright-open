// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassBlurDark (Sailfish.Silica.Background, internal: only the module's own
// files name it): a GlassBlur with the glassBlurDark row of Keel's Silica
// spec (design/silica-spec/6-background-gpu.adoc, section 9, B17 Q6 and
// ANSWERED B18 Q14): 192 x 192 Fit, SampleSize17, sigma 4.25, 3 repetitions,
// saturation x 1.4, value x 0.85 + 0. CommonFilters.glassBlurDark is one.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

GlassBlur {
    size: Qt.size(192, 192)
    sampleSize: SilicaPrivate.KernelPrivate.SampleSize17
    deviation: 4.25
    repetitions: 3
    saturationMultiplier: 1.4
    valueMultiplier: 0.85
    valueOffset: 0
}
