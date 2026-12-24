// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Materials (Sailfish.Silica.Background): the singleton of named Background
// materials, a PlatformMaterials (Keel's Silica spec, 6-background-gpu.adoc,
// section 3, "Materials singleton"): glass, blur, monochrome (the names in
// materialNames), opaqueColor and translucentColor. Use:
//   Background { material: Materials.glass; sourceItem: ...; patternItem: ...
//                property color color: ... }
pragma Singleton
import QtQuick

PlatformMaterials {
}
