// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The launcher grid's settings for IconGridViewBase, 0 where a key is not
// set. A file of its own: Nemo.Configuration may be missing, and then only
// this one does not load.
import QtQuick
import Nemo.Configuration 1.0

ConfigurationGroup {
    path: "/desktop/sailfish/experimental"

    property int launcher_horizontal_margin: 0
    property int launcher_rows_portrait: 0
    property int launcher_rows_landscape: 0
    property int launcher_columns_portrait: 0
    property int launcher_columns_landscape: 0
}
