// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// CoverActionList. API from the Silica public documentation (enabled,
// iconBackground, window); holds CoverAction children. `actions` lists them
// and trigger(id) fires the one at that index (none there: nothing), as
// Silica's.
import QtQuick

QtObject {
    id: list
    property bool enabled: true
    property bool iconBackground: false
    property var window: null
    onWindowChanged: if (window === undefined) window = null // reset
    property bool __keel_coveractionlist: true
    default property list<CoverAction> actions

    function trigger(id: int): void {
        if (id >= 0 && id < actions.length)
            actions[id].trigger()
    }
}
