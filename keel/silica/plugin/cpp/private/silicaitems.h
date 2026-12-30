// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// The native bases of Silica's items (Sailfish.Silica.private): a Qt Quick
// type with the SilicaItem `highlighted` and `palette` (palette.h), Keel's
// stand-ins for Silica's own native types. Names and API inferred from
// Silica's BSD QML:
//
//   SilicaItemBase    Item       (Keel's name; Sailfish.Silica's SilicaItem)
//   SilicaControlBase SilicaItemBase (Keel's name; Sailfish.Silica's
//                                 SilicaControl, TextBaseItem, PagedView)
//   SilicaMouseArea   MouseArea  (BackgroundItem, Button, Page, ...)
//   SilicaRectangle   Rectangle
//
// Each has
//   __keel_silica_style   true (palette.h: marks a Silica item)
//   highlighted           the Silica ancestor's, until set
//   palette               the item's own Palette
//
// A control (SilicaControlBase) is a focus scope, accepts every mouse button
// (it still ignores the events: alone it grabs nothing), and its
// `highlighted` starts set (false): it follows its ancestor only once reset.
// A Silica mouse area is a focus scope too, and its `highlighted` also
// starts set (false), following its ancestor only once reset. Only controls
// and Silica mouse areas pass their highlight down
// (__keel_highlight_source, palette.h): a plain SilicaItem is skipped.
//
// `highlighted` and `palette` are not FINAL, as in Silica: an app's file may
// declare a property of its own with either name (a FINAL one makes the whole
// file fail to load). The compiled QML loses nothing by it. The palettes
// below such an item keep reading the item's own two (palette.cpp).
//
// Native rather than QML (they were qml/SilicaItem.qml,
// qml/private/SilicaMouseArea.qml and SilicaRectangle.qml): they are in
// every list row and button, and each QML one added a component layer, a
// binding and a palette made by the QML engine.
#ifndef KEEL_SILICAITEMS_H
#define KEEL_SILICAITEMS_H

#include <QtQuick/private/qquickmousearea_p.h>
#include <QtQuick/private/qquickrectangle_p.h>

#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelPalette;

// What the item bases share: the palette, and `highlighted` following the
// palette's Silica ancestor until set.
class KeelSilicaStyle
{
public:
    explicit KeelSilicaStyle(QQuickItem *owner);

    KeelPalette *palette() const { return m_palette; }
    bool highlighted() const;
    // These return whether highlighted() changed.
    bool setHighlighted(bool highlighted);
    bool resetHighlighted();
    // The parent's highlight changed: does highlighted() follow it?
    bool followsParent() const { return !m_set; }

    void classBegin();
    void componentComplete();

private:
    KeelPalette *m_palette;
    bool m_set = false;
    bool m_value = false;
};

#define KEEL_SILICA_STYLE_ACCESSORS(Class)                                                         \
public:                                                                                            \
    bool silicaStyle() const { return true; }                                                      \
    bool highlighted() const { return m_style.highlighted(); }                                     \
    void setHighlighted(bool h)                                                                    \
    {                                                                                              \
        if (m_style.setHighlighted(h))                                                             \
            emit highlightedChanged();                                                             \
    }                                                                                              \
    void resetHighlighted()                                                                        \
    {                                                                                              \
        if (m_style.resetHighlighted())                                                            \
            emit highlightedChanged();                                                             \
    }                                                                                              \
    KeelPalette *silicaPalette() const { return m_style.palette(); }                               \
                                                                                                   \
private:                                                                                           \
    KeelSilicaStyle m_style{this};

class KeelSilicaItemBase : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SilicaItemBase)
    Q_PROPERTY(bool __keel_silica_style READ silicaStyle CONSTANT FINAL)
    Q_PROPERTY(bool highlighted READ highlighted WRITE setHighlighted RESET resetHighlighted
                       NOTIFY highlightedChanged)
    // Shadows QQuickItem::palette (Qt 6). Qt 6.10+ warns about a shadowing
    // property unless it is marked OVERRIDE, which older moc does not know.
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT OVERRIDE)
#else
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT)
#endif
    KEEL_SILICA_STYLE_ACCESSORS(KeelSilicaItemBase)

public:
    explicit KeelSilicaItemBase(QQuickItem *parent = nullptr);

signals:
    void highlightedChanged();

protected:
    void classBegin() override;
    void componentComplete() override;
};

class KeelSilicaControl : public KeelSilicaItemBase
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SilicaControlBase)
    Q_PROPERTY(bool __keel_highlight_source READ silicaStyle CONSTANT FINAL)

public:
    explicit KeelSilicaControl(QQuickItem *parent = nullptr);
};

class KeelSilicaMouseArea : public QQuickMouseArea
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SilicaMouseArea)
    Q_PROPERTY(bool __keel_silica_style READ silicaStyle CONSTANT FINAL)
    Q_PROPERTY(bool __keel_highlight_source READ silicaStyle CONSTANT FINAL)
    Q_PROPERTY(bool highlighted READ highlighted WRITE setHighlighted RESET resetHighlighted
                       NOTIFY highlightedChanged)
    // Shadows QQuickItem::palette (Qt 6). Qt 6.10+ warns about a shadowing
    // property unless it is marked OVERRIDE, which older moc does not know.
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT OVERRIDE)
#else
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT)
#endif
    // Keel's: `canceled` is the item's own signal and MouseArea's (another
    // item took the touch) does not reach it (RemorseBase.qml).
    Q_PROPERTY(bool _keelOwnCanceled MEMBER m_ownCanceled)
    KEEL_SILICA_STYLE_ACCESSORS(KeelSilicaMouseArea)

public:
    explicit KeelSilicaMouseArea(QQuickItem *parent = nullptr);

signals:
    void highlightedChanged();
    // Hides MouseArea's, which is passed on unless _keelOwnCanceled is set.
    // (`signal canceled` in QML over MouseArea's works too, but Qt 6 warns
    // about it in every app and means to refuse it.)
    void canceled();

protected:
    void classBegin() override;
    void componentComplete() override;

private:
    bool m_ownCanceled = false;
};

class KeelSilicaRectangle : public QQuickRectangle
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SilicaRectangle)
    Q_PROPERTY(bool __keel_silica_style READ silicaStyle CONSTANT FINAL)
    Q_PROPERTY(bool highlighted READ highlighted WRITE setHighlighted RESET resetHighlighted
                       NOTIFY highlightedChanged)
    // Shadows QQuickItem::palette (Qt 6). Qt 6.10+ warns about a shadowing
    // property unless it is marked OVERRIDE, which older moc does not know.
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT OVERRIDE)
#else
    Q_PROPERTY(KeelPalette *palette READ silicaPalette CONSTANT)
#endif
    KEEL_SILICA_STYLE_ACCESSORS(KeelSilicaRectangle)

public:
    explicit KeelSilicaRectangle(QQuickItem *parent = nullptr);

signals:
    void highlightedChanged();

protected:
    void classBegin() override;
    void componentComplete() override;
};

#endif // KEEL_SILICAITEMS_H
