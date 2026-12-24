// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Material (Sailfish.Silica.Background): Sailfish.Silica.private's
// MaterialPrivate under its public name, an empty wrapper (Keel's Silica
// spec, 6-background-gpu.adoc section 1, 24/12). Its shader texts default to
// Silica's default pair (section 2): a bare `Material {}` on a Background
// draws the sourceItem's texture with the patternItem's tile at 10 % over
// it (plugin/cpp/private/background.h).
import QtQuick
import Sailfish.Silica.private 1.0 as SilicaPrivate

SilicaPrivate.MaterialPrivate {
}
