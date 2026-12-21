// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextBaseItem (Sailfish.Silica.private 1.0): the native base of Silica's
// BSD private/TextBase.qml (TextField, TextArea). Clean-room, from Keel's
// Silica specification (text input).
//
// A Silica control: `palette` and `highlighted` come from the control base
// (SilicaItemBase, silicaitems.h; `highlighted` follows the Silica
// ancestor's until set, and again after a reset).
//
//   _editor                      the wrapped TextInput / TextEdit
//   _keyboardPalette             string; a change schedules a polish, and the
//                                polish writes it into the editor's
//                                `__inputMethodExtensions` under
//                                "keyboardPalette" (an empty one removes the
//                                key), so the keyboard draws that palette
//   horizontalAlignment          read/write/reset; setting it makes it
//                                explicit, a reset makes it implicit again
//                                and keeps the value
//   explicitHorizontalAlignment  read-only
//   setImplicitHorizontalAlignment(alignment)
//                                applies only while it is not explicit (the
//                                editor's own alignment, e.g. right-to-left
//                                text)
//
// Focus: the item keeps its editor's focus inside it (a focus scope), which
// TextBase.qml relies on: clearing the item's focus takes the editor's
// active focus, and focusing the item again gives it back.
#ifndef KEEL_TEXTBASEITEM_H
#define KEEL_TEXTBASEITEM_H

#include "silicaitems.h"

#include <QPointer>
#include <QString>

class KeelTextBaseItem : public KeelSilicaItemBase
{
    Q_OBJECT
    QML_NAMED_ELEMENT(TextBaseItem)
    Q_PROPERTY(QQuickItem *_editor READ editor WRITE setEditor NOTIFY editorChanged FINAL)
    Q_PROPERTY(QString _keyboardPalette READ keyboardPalette WRITE setKeyboardPalette
                       NOTIFY keyboardPaletteChanged FINAL)
    Q_PROPERTY(int horizontalAlignment READ horizontalAlignment WRITE setHorizontalAlignment
                       RESET resetHorizontalAlignment NOTIFY horizontalAlignmentChanged FINAL)
    Q_PROPERTY(bool explicitHorizontalAlignment READ explicitHorizontalAlignment
                       NOTIFY explicitHorizontalAlignmentChanged FINAL)

public:
    explicit KeelTextBaseItem(QQuickItem *parent = nullptr);

    QQuickItem *editor() const { return m_editor.data(); }
    void setEditor(QQuickItem *editor);

    QString keyboardPalette() const { return m_keyboardPalette; }
    void setKeyboardPalette(const QString &palette);

    int horizontalAlignment() const { return m_horizontalAlignment; }
    void setHorizontalAlignment(int alignment);
    void resetHorizontalAlignment();
    bool explicitHorizontalAlignment() const { return m_explicitAlignment; }

    Q_INVOKABLE void setImplicitHorizontalAlignment(int alignment);

signals:
    void editorChanged();
    void keyboardPaletteChanged();
    void horizontalAlignmentChanged();
    void explicitHorizontalAlignmentChanged();

protected:
    void updatePolish() override;

private:
    QPointer<QQuickItem> m_editor;
    QString m_keyboardPalette;
    int m_horizontalAlignment = Qt::AlignLeft;
    bool m_explicitAlignment = false;
};

#endif // KEEL_TEXTBASEITEM_H
