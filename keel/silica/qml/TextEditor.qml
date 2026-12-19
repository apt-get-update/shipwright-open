// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextEditor: enum holder for TextField/TextArea `backgroundStyle`
// (BackgroundStyle: UnderlineBackground = 0, FilledBackground = 1,
// NoBackground = 2; names from Silica's BSD private/TextBase.qml, numeric
// values Silica's).
import QtQml

QtObject {
    enum BackgroundStyle { UnderlineBackground, FilledBackground, NoBackground }
}
