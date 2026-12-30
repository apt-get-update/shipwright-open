// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GridItemRemorseContainer (private): the strip under a GridItem that shows
// its remorse banner when the item is too narrow for it (openRemorseBelow).
// Loaded by Silica's BSD GridItem.qml, whose ids it reads. Silica's own file
// is not open (no BSD header in sailfishsilica-qt5 1.2.156); Keel's
// own implementation:
//  - the strip starts at the view's left edge, just under the cell, as wide
//    as the view, and clips; its height follows the banner over 200 ms;
//  - GridItem gets `banner`, an item that fills the strip, not the strip:
//    RemorseItem makes itself a child of that item's parent and fills it;
//  - while the banner shows, the cell's content is hidden, the grid item
//    grows by the strip, and the rows below move down by it (SilicaGridView's
//    __silica_remorse_height);
//  - an open context menu goes first.
import QtQuick
import Sailfish.Silica 1.0 as S // Silica's Screen (an unqualified Screen is Qt Quick's)

Item {
    id: container

    readonly property Item remorse: gridItem.__silica_remorse_item
    readonly property Item _gridView: gridItem._gridView
    // SilicaGridView keeps a menu that is not made from a Component after it
    // closed: only an open one counts.
    readonly property bool _viewMenuOpen: !!_gridView && !!_gridView.__silica_contextmenu_instance
                                          && !!_gridView.__silica_contextmenu_instance._open
    readonly property bool _shown: !!remorse && !_viewMenuOpen
                                   && !(gridItem._menuItem && gridItem._menuItem.parent)
    readonly property bool _bannerActive: !!remorse && remorse.state === "active"

    parent: gridItem
    x: -gridItem.x
    y: gridItem.contentItem.height
    z: 1
    width: gridItem._flickable ? gridItem._flickable.width : S.Screen.width
    height: _shown && _bannerActive ? S.Theme.itemSizeMedium : 0
    clip: true

    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }

    on_BannerActiveChanged: if (_bannerActive) gridItem._calculateMenuOffset()

    Component.onCompleted: gridItem.__silica_remorse_content = banner

    Item {
        id: banner
        anchors.fill: parent
    }

    states: State {
        name: "remorse"
        when: container._shown

        PropertyChanges {
            target: gridItem
            z: 1000
            implicitHeight: gridItem.contentItem.height + container.height
        }
        PropertyChanges {
            target: gridItem.contentItem
            opacity: container.remorse && container.remorse.state !== "" ? 0 : 1
        }
    }

    Binding {
        // RestoreNone: when the remorse item goes, the view itself animates
        // its height back to 0 from where it is.
        when: !!container.remorse && !!container._gridView && !container._viewMenuOpen
        target: container._gridView
        property: "__silica_remorse_height"
        value: container.height
        restoreMode: Binding.RestoreNone
    }

    Connections {
        target: container._gridView
        function onWidthChanged() { gridItem._calculateMenuOffset() }
    }
}
