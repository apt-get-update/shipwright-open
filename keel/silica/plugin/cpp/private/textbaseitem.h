// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// TextBaseItem (Sailfish.Silica.private 1.0): the native base of Silica's
// BSD private/TextBase.qml (TextField, TextArea). Clean-room, from Keel's
// Silica specification (text input).
//
// A Silica control: `palette`, `highlighted` and the focus scope come from
// the control base (SilicaControlBase, silicaitems.h).
//
//   _editor                      the wrapped TextInput / TextEdit
//   _keyboardPalette             string; a change schedules a polish, and the
//                                polish writes it into the editor's
//                                `__inputMethodExtensions` under
//                                "palette", the key the keyboard reads (an
//                                empty one removes it); an active editor
//                                makes the keyboard read it again
//   horizontalAlignment          read/write/reset; setting it makes it
//                                explicit, a reset makes it implicit again
//                                and keeps the value
//   explicitHorizontalAlignment  read-only
//   setImplicitHorizontalAlignment(alignment)
//                                applies only while it is not explicit (the
//                                editor's own alignment, e.g. right-to-left
//                                text)
//   HAlignment                   the values of horizontalAlignment, those of
//                                TextInput: TextField.AlignHCenter
//
// None of these is FINAL: an app may declare its own (silicaitems.h).
//
// Focus: the item keeps its editor's focus inside it (a focus scope), which
// TextBase.qml relies on: clearing the item's focus takes the editor's
// active focus, and focusing the item again gives it back.
#ifndef KEEL_TEXTBASEITEM_H
#define KEEL_TEXTBASEITEM_H

#include "silicaitems.h"

#include <QPointer>
#include <QString>

class KeelTextBaseItem : public KeelSilicaControl
{
    Q_OBJECT
    QML_NAMED_ELEMENT(TextBaseItem)
    Q_PROPERTY(QQuickItem *_editor READ editor WRITE setEditor NOTIFY editorChanged)
    Q_PROPERTY(QString _keyboardPalette READ keyboardPalette WRITE setKeyboardPalette
                       NOTIFY keyboardPaletteChanged)
    Q_PROPERTY(int horizontalAlignment READ horizontalAlignment WRITE setHorizontalAlignment
                       RESET resetHorizontalAlignment NOTIFY horizontalAlignmentChanged)
    Q_PROPERTY(bool explicitHorizontalAlignment READ explicitHorizontalAlignment
                       NOTIFY explicitHorizontalAlignmentChanged)

public:
    enum HAlignment { AlignLeft = Qt::AlignLeft, AlignRight = Qt::AlignRight, AlignHCenter = Qt::AlignHCenter };
    Q_ENUM(HAlignment)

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
