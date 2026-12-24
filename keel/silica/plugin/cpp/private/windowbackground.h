// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// ApplicationBackground (Sailfish.Silica): the ApplicationWindow.background
// group (documented as preliminary API). Clean-room from
// design/silica-spec/5-app-window-cover.adoc (BACKGROUND_ATTRIBUTES) and
// 6-background-gpu.adoc section 9 (with its B15 corrections) and
// 0-api-reference.adoc:
//
// * wallpaper: a JS value (a Component), default undefined; image: a url,
//   plainly stored; _windowComponent: a Component, weakly held.
// * filter and material: strings that follow Theme until written from QML
//   (a reset follows again): filter = Theme._wallpaperFilter, or "glassBlur"
//   when that is empty; material = Theme._backgroundMaterial, or "glass".
//   color: follows Theme._wallpaperOverlayColor the same way (B17 Q10).
//   Keel extra: _colorExplicit, true while color is written (Keel's own
//   drawing of the window background only uses a colour the app set).
// * The wallpaper window: once the object is complete, the first time
//   _windowComponent is set and wallpaper is not undefined, the component is
//   made in its own context (a child of the component's creation context;
//   a bound component, `pragma ComponentBehavior: Bound`, in its creation
//   context itself, the only one Qt 6 allows); anything but a WallpaperWindow is deleted; the
//   window gets parentWindow = the QQuickWindow the ApplicationWindow item is
//   in, set again on every scene change of that item (null when it leaves
//   its window; B17 Q9), then creation completes. At most once. On the
//   phone Keel's ApplicationWindow sets _windowComponent (Silica's
//   wallpaper window component); off the phone it does not and draws the
//   app's wallpaper in its own window (see ApplicationWindow.qml).
// * patternChanged exists (0-api-reference) but nothing emits it.
//
// `color` and `material` remember whether the app wrote them: a write marks
// them explicit (even with the default value), a reset (`= undefined`)
// restores the default and clears the mark. attributesChanged() is emitted
// when what _attributes() returns may have changed: a write or reset that
// changes the explicit mark, or a change of an explicit value.
#ifndef KEEL_WINDOWBACKGROUND_H
#define KEEL_WINDOWBACKGROUND_H

#include <QColor>
#include <QJSValue>
#include <QObject>
#include <QPointer>
#include <QQmlComponent>
#include <QQmlParserStatus>
#include <QString>
#include <QUrl>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class QQuickItem;
class QWindow;

class KeelWindowBackground : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_NAMED_ELEMENT(ApplicationBackground)
    Q_PROPERTY(QJSValue wallpaper READ wallpaper WRITE setWallpaper NOTIFY wallpaperChanged FINAL)
    Q_PROPERTY(QUrl image READ image WRITE setImage NOTIFY imageChanged FINAL)
    Q_PROPERTY(QString filter READ filter WRITE setFilter RESET resetFilter NOTIFY filterChanged FINAL)
    Q_PROPERTY(QColor color READ color WRITE setColor RESET resetColor NOTIFY colorChanged FINAL)
    Q_PROPERTY(bool _colorExplicit READ colorExplicit NOTIFY attributesChanged FINAL)
    Q_PROPERTY(QString material READ material WRITE setMaterial RESET resetMaterial NOTIFY materialChanged FINAL)
    Q_PROPERTY(QQmlComponent *_windowComponent READ windowComponent WRITE setWindowComponent RESET resetWindowComponent NOTIFY windowComponentChanged FINAL)

public:
    explicit KeelWindowBackground(QObject *parent = nullptr);
    ~KeelWindowBackground() override;

    QJSValue wallpaper() const { return m_wallpaper; }
    void setWallpaper(const QJSValue &wallpaper);
    QUrl image() const { return m_image; }
    void setImage(const QUrl &image);
    QString filter() const;
    void setFilter(const QString &filter);
    void resetFilter();
    QColor color() const;
    void setColor(const QColor &color);
    void resetColor();
    bool colorExplicit() const { return m_colorSet; }
    QString material() const;
    void setMaterial(const QString &material);
    void resetMaterial();
    QQmlComponent *windowComponent() const { return m_windowComponent; }
    void setWindowComponent(QQmlComponent *component);
    void resetWindowComponent() { setWindowComponent(nullptr); }

    // BACKGROUND_ATTRIBUTES: a compact JSON object of the explicit values,
    // "backgroundMaterial", "color" (#AARRGGBB) and, when the window's
    // palette has an explicit colour scheme, "colorScheme"; undefined when
    // none is explicit.
    Q_INVOKABLE QVariant _attributes(bool colorSchemeExplicit, int colorScheme) const;
    // The wallpaper window made from _windowComponent, or null.
    Q_INVOKABLE QObject *_wallpaperWindow() const { return m_window; }

    void classBegin() override;
    void componentComplete() override;

signals:
    void wallpaperChanged();
    void imageChanged();
    void filterChanged();
    void colorChanged();
    void materialChanged();
    void patternChanged();
    void windowComponentChanged();
    void attributesChanged();

private slots:
    void themeChanged();
    void updateParentWindow();

private:
    QString themeString(const char *name, const QString &fallback) const;
    QWindow *appWindow() const;
    void maybeCreateWindow();

    QJSValue m_wallpaper;
    QUrl m_image;
    QString m_filter;
    bool m_filterSet = false;
    QString m_followedFilter;
    QColor m_color;
    bool m_colorSet = false;
    QColor m_followedColor = QColor(0, 0, 0, 153);
    QString m_material;
    bool m_materialSet = false;
    QString m_followedMaterial;
    QPointer<QQmlComponent> m_windowComponent;
    QPointer<QObject> m_theme;
    QPointer<QQuickItem> m_item;
    QPointer<QObject> m_window;
    bool m_complete = true;
    bool m_windowCreated = false;
};

#endif
