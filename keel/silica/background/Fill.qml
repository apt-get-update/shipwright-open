// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Fill (Sailfish.Silica.Background): the fill modes of the Background
// module's images and resize filters (FilteredImage.fillMode,
// ResizeFilter.fillMode). Names and values from the background spec
// (design/silica-spec/6-background-gpu.adoc, section 1): Fill.Mode Stretch 0,
// PreserveAspectFit 1, PreserveAspectByExpanding 2.
import QtQml

QtObject {
    enum Mode { Stretch = 0, PreserveAspectFit = 1, PreserveAspectByExpanding = 2 }
}
