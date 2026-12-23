// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GlassBlurLight (Sailfish.Silica.Background, internal: only the module's
// own files name it): a GlassBlur with the glassBlurLight row of Keel's
// Silica spec (design/silica-spec/6-background-gpu.adoc, section 9, B17 Q6
// and ANSWERED B18 Q14): 128 x 128 Fit, SampleSize17, sigma 4, 4
// repetitions, saturation x 1.4, value x 1.6 + 0.35.
// CommonFilters.glassBlurLight is one.
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

GlassBlur {
    size: Qt.size(128, 128)
    sampleSize: SilicaPrivate.KernelPrivate.SampleSize17
    deviation: 4
    repetitions: 4
    saturationMultiplier: 1.4
    valueMultiplier: 1.6
    valueOffset: 0.35
}
