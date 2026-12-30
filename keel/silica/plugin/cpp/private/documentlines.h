// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// DocumentLines (Sailfish.Silica.private, Keel's own): Qt 5's distance from
// line to line in a text laid out by a QTextDocument, that is TextEdit and
// rich Text.
//
// A document steps by ascent + descent + leading in Qt 6, by ascent +
// descent in Qt 5. With the metrics of linemetrics.h the leading is often
// -1 (FreeType's height, rounded to the nearest pixel, less the ascent and
// the descent, each rounded up), so every line but a paragraph's last came
// out a pixel short. A minimum line height on the paragraphs, ascent +
// descent of the font, gives the step back; it moves nothing within a line.
// A font whose leading is not negative needs none, and gets none.
//
//   editor   a TextEdit; its document is followed
//   font     the font the text is laid out in
//
// A paragraph with a line height of its own (HTML's, or Text.lineHeight) is
// left alone. Paragraphs of several fonts take the smallest one's height:
// their taller lines keep Qt 6's step, a pixel less at most sizes.
#ifndef KEEL_DOCUMENTLINES_H
#define KEEL_DOCUMENTLINES_H

#include <QFont>
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QTextDocument>
#include <QtQml/qqmlregistration.h>

class KeelDocumentLines : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(DocumentLines)
    Q_PROPERTY(QQuickItem *editor READ editor WRITE setEditor NOTIFY editorChanged FINAL)
    Q_PROPERTY(QFont font READ font WRITE setFont NOTIFY fontChanged FINAL)

public:
    explicit KeelDocumentLines(QObject *parent = nullptr);

    QQuickItem *editor() const { return m_editor; }
    void setEditor(QQuickItem *editor);
    QFont font() const { return m_font; }
    void setFont(const QFont &font);

    QTextDocument *document() const { return m_document; }
    void setDocument(QTextDocument *document);

signals:
    void editorChanged();
    void fontChanged();

private:
    void contentsChange(int from, int removed, int added);
    // The paragraphs from position `from` to `to`.
    void apply(int from, int to, bool dropUndo = false);
    void applyAll();

    QPointer<QQuickItem> m_editor;
    QPointer<QTextDocument> m_document;
    QFont m_font;
    int m_from = 0;
    int m_to = 0;
    bool m_applying = false;
};

#endif // KEEL_DOCUMENTLINES_H
