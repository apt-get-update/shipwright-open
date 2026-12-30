// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextEditorLabel: the small label under a TextField or TextArea (`label`),
// the default labelComponent of Silica's BSD private/TextBase.qml; an app
// uses it in a labelComponent of its own, with `editor` set to the field.
// Silica's own file is not open (no BSD header in sailfishsilica-qt5
// 1.2.156); Keel's own implementation. Faded out while the field is
// empty and hideLabelOnEmptyField is set (the placeholder shows the label
// then); it keeps its place.
import QtQuick
import Sailfish.Silica 1.0

Label {
    id: root

    property var editor

    text: editor ? editor.label : ""
    color: editor && editor.errorHighlight ? palette.errorColor
           : (highlighted ? palette.secondaryHighlightColor : palette.secondaryColor)
    font.pixelSize: Theme.fontSizeSmall
    truncationMode: TruncationMode.Fade
    // undefined: back to Text's own, by the text's direction.
    horizontalAlignment: editor && editor.explicitHorizontalAlignment ? editor.horizontalAlignment : undefined
    opacity: editor && editor._isEmpty && editor.hideLabelOnEmptyField ? 0.0 : 1.0
    Behavior on opacity { FadeAnimation {} }

    Component.onCompleted: {
        if (!editor)
            console.warn("TextEditorLabel: set editor to the TextField or TextArea the label belongs to")
    }
}
