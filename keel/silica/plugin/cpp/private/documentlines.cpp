// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// See documentlines.h.

#include "documentlines.h"

#include <QFontMetricsF>
#include <QQuickTextDocument>
#include <QTextBlock>
#include <QTextCursor>

namespace {

// Marks the line height as this class's own.
constexpr int kOwnLineHeight = QTextFormat::UserProperty + 0x4b31;

// The least height of a line in `font`; 0: Qt's own step is right.
qreal lineHeight(const QFont &font)
{
    const QFontMetricsF metrics(font);
    return metrics.leading() < 0 ? metrics.ascent() + metrics.descent() : 0;
}

qreal lineHeight(const QTextBlock &block, const QFont &font)
{
    qreal height = -1;
    for (auto it = block.begin(); !it.atEnd(); ++it) {
        const QTextCharFormat format = it.fragment().charFormat();
        if (format.isImageFormat())
            continue;
        const qreal h = lineHeight(format.font().resolve(font));
        height = height < 0 ? h : qMin(height, h);
    }
    return height < 0 ? lineHeight(block.charFormat().font().resolve(font)) : height;
}

} // namespace

KeelDocumentLines::KeelDocumentLines(QObject *parent)
    : QObject(parent)
{
}

void KeelDocumentLines::setEditor(QQuickItem *editor)
{
    if (m_editor == editor)
        return;
    m_editor = editor;
    auto *document = editor ? editor->property("textDocument").value<QQuickTextDocument *>() : nullptr;
    setDocument(document ? document->textDocument() : nullptr);
    emit editorChanged();
}

void KeelDocumentLines::setFont(const QFont &font)
{
    if (m_font == font)
        return;
    m_font = font;
    applyAll();
    emit fontChanged();
}

void KeelDocumentLines::setDocument(QTextDocument *document)
{
    if (m_document == document)
        return;
    if (m_document)
        disconnect(m_document, nullptr, this, nullptr);
    m_document = document;
    if (!document)
        return;
    connect(document, &QTextDocument::contentsChange, this, &KeelDocumentLines::contentsChange);
    connect(document, &QTextDocument::contentsChanged, this, [this] { apply(m_from, m_to); });
    applyAll();
}

// A new text starts from an emptied document: the format set on its one
// paragraph here is the one the new paragraphs take, so they are laid out
// once. Anything else is looked at when the change is complete (typing keeps
// the paragraph's format, so there is nothing to do).
void KeelDocumentLines::contentsChange(int from, int, int added)
{
    m_from = from;
    m_to = from + added;
    if (m_document->isEmpty())
        apply(0, 0);
}

void KeelDocumentLines::applyAll()
{
    if (m_document)
        apply(0, m_document->characterCount(), true);
}

void KeelDocumentLines::apply(int from, int to, bool dropUndo)
{
    if (m_applying)
        return;
    m_applying = true;
    // Not a step the user can undo: a document whose heights change with its
    // font loses its undo history.
    dropUndo = dropUndo && m_document->isUndoRedoEnabled();
    QTextCursor cursor;
    for (QTextBlock block = m_document->findBlock(from); block.isValid() && block.position() <= to; block = block.next()) {
        QTextBlockFormat format = block.blockFormat();
        const int type = format.lineHeightType();
        const bool own = type == QTextBlockFormat::MinimumHeight && format.hasProperty(kOwnLineHeight);
        if (!own && type != QTextBlockFormat::SingleHeight)
            continue;
        const qreal height = lineHeight(block, m_font);
        if (height == (own ? format.lineHeight() : 0))
            continue;
        if (height > 0) {
            format.setLineHeight(height, QTextBlockFormat::MinimumHeight);
            format.setProperty(kOwnLineHeight, true);
        } else {
            format.clearProperty(QTextFormat::LineHeight);
            format.clearProperty(QTextFormat::LineHeightType);
            format.clearProperty(kOwnLineHeight);
        }
        if (cursor.isNull()) {
            if (dropUndo)
                m_document->setUndoRedoEnabled(false);
            cursor = QTextCursor(m_document);
            cursor.beginEditBlock();
        }
        cursor.setPosition(block.position());
        cursor.setBlockFormat(format);
    }
    if (!cursor.isNull()) {
        cursor.endEditBlock();
        if (dropUndo)
            m_document->setUndoRedoEnabled(true);
    }
    m_applying = false;
}
