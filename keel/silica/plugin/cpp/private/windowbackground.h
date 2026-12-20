// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WindowBackground: the ApplicationWindow.background group (documented as
// preliminary API): color, material, filter, image, wallpaper. Clean-room
// from design/silica-spec/5-app-window-cover.adoc (BACKGROUND_ATTRIBUTES).
//
// `color` and `material` remember whether the app wrote them: a write marks
// them explicit (even with the default value), a reset (`= undefined`)
// restores the default and clears the mark. The defaults: color transparent
// (Keel draws no background colour; Silica's is Theme.wallpaperOverlayColor,
// which Keel's Theme does not have), material Theme.backgroundMaterial,
// "glass" (Keel's Theme has none). attributesChanged() is emitted when what
// _attributes() returns may have changed: a write or reset that changes the
// explicit mark, or a change of an explicit value.
#ifndef KEEL_WINDOWBACKGROUND_H
#define KEEL_WINDOWBACKGROUND_H

#include <QColor>
#include <QObject>
#include <QString>
#include <QUrl>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class KeelWindowBackground : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(WindowBackground)
    Q_PROPERTY(QColor color READ color WRITE setColor RESET resetColor NOTIFY colorChanged FINAL)
    Q_PROPERTY(QString material READ material WRITE setMaterial RESET resetMaterial NOTIFY materialChanged FINAL)
    Q_PROPERTY(QString filter MEMBER m_filter NOTIFY filterChanged FINAL)
    Q_PROPERTY(QUrl image MEMBER m_image NOTIFY imageChanged FINAL)
    Q_PROPERTY(QVariant wallpaper MEMBER m_wallpaper NOTIFY wallpaperChanged FINAL)

public:
    explicit KeelWindowBackground(QObject *parent = nullptr);

    QColor color() const;
    void setColor(const QColor &color);
    void resetColor();
    QString material() const;
    void setMaterial(const QString &material);
    void resetMaterial();

    // BACKGROUND_ATTRIBUTES: a compact JSON object of the explicit values,
    // "backgroundMaterial", "color" (#AARRGGBB) and, when the window's
    // palette has an explicit colour scheme, "colorScheme"; undefined when
    // none is explicit.
    Q_INVOKABLE QVariant _attributes(bool colorSchemeExplicit, int colorScheme) const;

signals:
    void colorChanged();
    void materialChanged();
    void filterChanged();
    void imageChanged();
    void wallpaperChanged();
    void attributesChanged();

private:
    QColor m_color;
    bool m_colorSet = false;
    QString m_material;
    bool m_materialSet = false;
    QString m_filter;
    QUrl m_image;
    QVariant m_wallpaper;
};

#endif
