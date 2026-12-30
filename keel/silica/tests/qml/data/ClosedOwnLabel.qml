// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// A field with a label of the app's own, for tst_closed_texteditorlabel:
// only the public module is imported, as in an app.
import QtQuick 2.6
import Sailfish.Silica 1.0

TextField {
    id: own

    label: "Own"
    labelComponent: Component {
        TextEditorLabel {
            objectName: "ownLabel"
            editor: own
        }
    }
}
