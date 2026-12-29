// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see textbaseitem.h.

#include "textbaseitem.h"

#include <QGuiApplication>
#include <QInputMethod>
#include <QJSValue>
#include <QVariantMap>

static const char inputMethodExtensions[] = "__inputMethodExtensions";

KeelTextBaseItem::KeelTextBaseItem(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
}

void KeelTextBaseItem::setEditor(QQuickItem *editor)
{
    if (m_editor == editor)
        return;
    m_editor = editor;
    emit editorChanged();
}

// The keyboard learns the palette on the next polish, not at once.
void KeelTextBaseItem::setKeyboardPalette(const QString &palette)
{
    if (m_keyboardPalette == palette)
        return;
    m_keyboardPalette = palette;
    emit keyboardPaletteChanged();
    polish();
}

void KeelTextBaseItem::setHorizontalAlignment(int alignment)
{
    const bool changed = alignment != m_horizontalAlignment;
    m_horizontalAlignment = alignment;
    if (!m_explicitAlignment) {
        m_explicitAlignment = true;
        if (changed)
            emit horizontalAlignmentChanged();
        emit explicitHorizontalAlignmentChanged();
    } else if (changed) {
        emit horizontalAlignmentChanged();
    }
}

// Implicit again; the value stays until the next implicit one. Nothing to
// do when it is implicit already.
void KeelTextBaseItem::resetHorizontalAlignment()
{
    if (!m_explicitAlignment)
        return;
    m_explicitAlignment = false;
    emit explicitHorizontalAlignmentChanged();
}

void KeelTextBaseItem::setImplicitHorizontalAlignment(int alignment)
{
    if (m_explicitAlignment || alignment == m_horizontalAlignment)
        return;
    m_horizontalAlignment = alignment;
    emit horizontalAlignmentChanged();
}

void KeelTextBaseItem::updatePolish()
{
    KeelSilicaControl::updatePolish();
    if (!m_editor)
        return;
    QVariant current = m_editor->property(inputMethodExtensions);
    if (current.metaType() == QMetaType::fromType<QJSValue>())
        current = current.value<QJSValue>().toVariant();
    QVariantMap map = current.toMap();
    if (m_keyboardPalette.isEmpty())
        map.remove(QStringLiteral("palette"));
    else
        map.insert(QStringLiteral("palette"), m_keyboardPalette);
    if (map == current.toMap())
        return;
    m_editor->setProperty(inputMethodExtensions, map);
    if (m_editor->hasActiveFocus())
        QGuiApplication::inputMethod()->update(Qt::ImPlatformData);
}
