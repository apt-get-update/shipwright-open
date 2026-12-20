// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see windowbackground.h.

#include "windowbackground.h"

#include <QJsonDocument>
#include <QJsonObject>

static QColor defaultColor()
{
    return QColor(Qt::transparent);
}

static QString defaultMaterial()
{
    return QStringLiteral("glass");
}

KeelWindowBackground::KeelWindowBackground(QObject *parent)
    : QObject(parent)
{
}

QColor KeelWindowBackground::color() const
{
    return m_colorSet ? m_color : defaultColor();
}

void KeelWindowBackground::setColor(const QColor &color)
{
    const bool wasSet = m_colorSet;
    const QColor before = this->color();
    m_colorSet = true;
    m_color = color;
    if (before != color)
        emit colorChanged();
    if (!wasSet || before != color)
        emit attributesChanged();
}

void KeelWindowBackground::resetColor()
{
    if (!m_colorSet)
        return;
    const QColor before = color();
    m_colorSet = false;
    if (before != color())
        emit colorChanged();
    emit attributesChanged();
}

QString KeelWindowBackground::material() const
{
    return m_materialSet ? m_material : defaultMaterial();
}

void KeelWindowBackground::setMaterial(const QString &material)
{
    const bool wasSet = m_materialSet;
    const QString before = this->material();
    m_materialSet = true;
    m_material = material;
    if (before != material)
        emit materialChanged();
    if (!wasSet || before != material)
        emit attributesChanged();
}

void KeelWindowBackground::resetMaterial()
{
    if (!m_materialSet)
        return;
    const QString before = material();
    m_materialSet = false;
    if (before != material())
        emit materialChanged();
    emit attributesChanged();
}

QVariant KeelWindowBackground::_attributes(bool colorSchemeExplicit, int colorScheme) const
{
    QJsonObject attributes;
    if (colorSchemeExplicit)
        attributes.insert(QStringLiteral("colorScheme"), colorScheme);
    if (m_colorSet)
        attributes.insert(QStringLiteral("color"), m_color.name(QColor::HexArgb));
    if (m_materialSet)
        attributes.insert(QStringLiteral("backgroundMaterial"), m_material);
    if (attributes.isEmpty())
        return QVariant();
    return QString::fromUtf8(QJsonDocument(attributes).toJson(QJsonDocument::Compact));
}
