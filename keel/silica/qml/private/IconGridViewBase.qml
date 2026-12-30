// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// IconGridViewBase (Sailfish.Silica.private): a SilicaGridView with the
// launcher's cells: so many columns and rows of icons to a page. As in Silica:
//  - at least 4 columns and 6 rows (6 and 3 in landscape), more where
//    `minimumCellWidth` and `minimumCellHeight` leave room;
//  - the cells are widened so that the icons of the outer columns, not their
//    cells, end at `horizontalMargin`: the view may be wider than its parent,
//    and is centred in it;
//  - dconf's /desktop/sailfish/experimental/launcher_* win over the margin,
//    the rows and the columns while they are set (not 0), live.
import QtQuick
import Sailfish.Silica 1.0
import Sailfish.Silica 1.0 as KeelSilica
import "Util.js" as SilicaUtil

SilicaGridView {
    id: gridView

    property int pageHeight: height
    property int horizontalMargin: _launcherConfig && _launcherConfig.launcher_horizontal_margin !== 0
                                   ? _launcherConfig.launcher_horizontal_margin
                                   : Math.max(!isPortrait && KeelSilica.Screen.topCutout.height > 0
                                              ? KeelSilica.Screen.topCutout.height + Theme.paddingSmall : 0,
                                              largeScreen ? 6 * Theme.paddingLarge
                                                          : Theme.paddingLarge + Theme.paddingSmall)
    property int launcherItemSpacing: Theme.paddingSmall
    property real minimumDelegateSize: Theme.iconSizeLauncher

    readonly property Item _page: SilicaUtil.findPage(gridView)
    property int orientation: _page ? _page.orientation : Orientation.Portrait
    property bool isPortrait: orientation === Orientation.Portrait || orientation === Orientation.PortraitInverted
    readonly property bool largeScreen: KeelSilica.Screen.sizeCategory >= KeelSilica.Screen.Large

    property real minimumCellWidth: largeScreen ? Theme.itemSizeExtraLarge * 1.6
                                                : Theme.iconSizeLauncher + Theme.paddingLarge + Theme.paddingMedium
    property real minimumCellHeight: largeScreen ? Theme.itemSizeExtraLarge * 1.6
                                                 : Theme.iconSizeLauncher + Theme.paddingLarge + Theme.paddingMedium
                                                   + launcherLabelMetrics.height + launcherItemSpacing
    property real launcherLabelFontSize: Theme.fontSizeTiny

    property int rows: {
        var wanted = _launcherConfig ? (isPortrait ? _launcherConfig.launcher_rows_portrait
                                                   : _launcherConfig.launcher_rows_landscape) : 0
        return wanted > 0 ? wanted : Math.max(isPortrait ? 6 : 3, Math.floor(pageHeight / minimumCellHeight))
    }
    property int columns: {
        var wanted = _launcherConfig ? (isPortrait ? _launcherConfig.launcher_columns_portrait
                                                   : _launcherConfig.launcher_columns_landscape) : 0
        return wanted > 0 ? wanted : Math.max(isPortrait ? 4 : 6, Math.floor(_parentWidth / minimumCellWidth))
    }
    property int initialCellWidth: (_parentWidth - 2 * horizontalMargin) / columns

    readonly property real _parentWidth: parent ? parent.width : 0
    // Null without Nemo.Configuration.
    property QtObject _launcherConfig

    // A single column has no other to share the room with.
    cellWidth: Math.floor(initialCellWidth
                          + (columns > 1 ? (initialCellWidth - minimumDelegateSize) / (columns - 1) : 0))
    cellHeight: Math.round(pageHeight / rows)
    width: cellWidth * columns
    x: Math.round((_parentWidth - width) / 2)

    FontMetrics {
        id: launcherLabelMetrics
        font.family: Theme.fontFamily
        font.pixelSize: gridView.launcherLabelFontSize
    }

    Component.onCompleted: {
        var component = Qt.createComponent(Qt.resolvedUrl("IconGridViewConfig.qml"))
        if (component.status === Component.Ready)
            _launcherConfig = component.createObject(gridView)
    }
}
