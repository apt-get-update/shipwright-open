// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Theme singleton of Sailfish.Silica, in C++ (it was qml/Theme.qml). API
// (names, types, methods) from the Silica public documentation;
// implementation clean-room, values unchanged from the QML version.
// Colours come from Keel.Ambience (Rust, plugin/src/ambience.rs), which
// resolves keel-shell's forwarded ambience, KEEL_THEME_* overrides and Keel's
// dark default. Sizes are base values at pixelRatio 1.0 scaled by pixelRatio,
// except the page margin and the button widths, which follow the screen
// width; at pixelRatio 1.5 (the Jolla Phone's z1.5 theme) Silica's own values
// read on the phone. The measurements are in keel/silica/tests/screenshots/
// reference/SOURCES.md.
//
// In C++ because every Silica component reads it: its helpers (rgba() alone
// about 58 times per page) ran as JavaScript in the QML version, and typed
// C++ properties let qmlcachegen compile the bindings that read them.
#ifndef KEEL_THEME_H
#define KEEL_THEME_H

#include <cmath>

#include <QColor>
#include <QObject>
#include <QPointer>
#include <QSize>
#include <QString>
#include <QUrl>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

#include "themerules.h"
#include "colorrules.h"

class QQmlEngine;
class QJSEngine;
class QScreen;

class KeelTheme : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Theme)
    QML_SINGLETON

    // Ambience colours
    Q_PROPERTY(int colorScheme READ colorScheme NOTIFY colorSchemeChanged FINAL)
    Q_PROPERTY(QColor highlightColor READ highlightColor NOTIFY highlightColorChanged FINAL)
    Q_PROPERTY(QColor primaryColor READ primaryColor NOTIFY primaryColorChanged FINAL)
    Q_PROPERTY(QColor secondaryColor READ secondaryColor NOTIFY secondaryColorChanged FINAL)
    Q_PROPERTY(QColor secondaryHighlightColor READ secondaryHighlightColor NOTIFY secondaryHighlightColorChanged FINAL)
    Q_PROPERTY(QColor highlightBackgroundColor READ highlightBackgroundColor NOTIFY highlightBackgroundColorChanged FINAL)
    Q_PROPERTY(QColor highlightDimmerColor READ highlightDimmerColor NOTIFY highlightDimmerColorChanged FINAL)
    Q_PROPERTY(QColor overlayBackgroundColor READ overlayBackgroundColor NOTIFY overlayBackgroundColorChanged FINAL)
    Q_PROPERTY(QColor errorColor READ errorColor NOTIFY errorColorChanged FINAL)
    Q_PROPERTY(QColor backgroundGlowColor READ backgroundGlowColor NOTIFY backgroundGlowColorChanged FINAL)
    Q_PROPERTY(QColor _coverOverlayColor READ coverOverlayColor NOTIFY coverOverlayColorChanged FINAL)
    // Silica's ambience pictures (Theme::backgroundImage,
    // Theme::homeBackgroundImage; 3-look.adoc "Theme.patternImage default"):
    // the ambience's app picture, else Silica's default wallpaper file; the
    // home picture, else empty (Keel.Ambience has no home picture).
    Q_PROPERTY(QUrl backgroundImage READ backgroundImageUrl NOTIFY backgroundImageChanged FINAL)
    Q_PROPERTY(QUrl _homeBackgroundImage READ homeBackgroundImage NOTIFY homeBackgroundImageChanged FINAL)
    // Documented as "color" but used as an opacity (see the Theme docs example).
    Q_PROPERTY(qreal highlightBackgroundOpacity READ highlightBackgroundOpacity NOTIFY highlightBackgroundOpacityChanged FINAL)
    Q_PROPERTY(QColor lightPrimaryColor READ lightPrimaryColor CONSTANT FINAL)
    // Measured on the Jolla Phone (Sailfish OS 5, dark and light ambiences):
    // opaque, not white at opacityHigh.
    Q_PROPERTY(QColor lightSecondaryColor READ lightSecondaryColor CONSTANT FINAL)
    Q_PROPERTY(QColor darkPrimaryColor READ darkPrimaryColor CONSTANT FINAL)
    Q_PROPERTY(QColor darkSecondaryColor READ darkSecondaryColor CONSTANT FINAL)

    // Fonts
    Q_PROPERTY(QString fontFamily READ fontFamily NOTIFY fontFamilyChanged FINAL)
    Q_PROPERTY(QString fontFamilyHeading READ fontFamilyHeading NOTIFY fontFamilyHeadingChanged FINAL)
    // User font-size scaling is not forwarded yet; the *Base values equal the
    // scaled ones until it is.
    Q_PROPERTY(qreal _fontScale READ fontScale CONSTANT FINAL)
    Q_PROPERTY(int fontSizeTinyBase READ fontSizeTinyBase NOTIFY fontSizeTinyBaseChanged FINAL)
    Q_PROPERTY(int fontSizeExtraSmallBase READ fontSizeExtraSmallBase NOTIFY fontSizeExtraSmallBaseChanged FINAL)
    Q_PROPERTY(int fontSizeSmallBase READ fontSizeSmallBase NOTIFY fontSizeSmallBaseChanged FINAL)
    Q_PROPERTY(int fontSizeMediumBase READ fontSizeMediumBase NOTIFY fontSizeMediumBaseChanged FINAL)
    Q_PROPERTY(int fontSizeLargeBase READ fontSizeLargeBase NOTIFY fontSizeLargeBaseChanged FINAL)
    Q_PROPERTY(int fontSizeExtraLargeBase READ fontSizeExtraLargeBase NOTIFY fontSizeExtraLargeBaseChanged FINAL)
    Q_PROPERTY(int fontSizeHugeBase READ fontSizeHugeBase NOTIFY fontSizeHugeBaseChanged FINAL)
    Q_PROPERTY(int fontSizeTiny READ fontSizeTiny NOTIFY fontSizeTinyChanged FINAL)
    Q_PROPERTY(int fontSizeExtraSmall READ fontSizeExtraSmall NOTIFY fontSizeExtraSmallChanged FINAL)
    Q_PROPERTY(int fontSizeSmall READ fontSizeSmall NOTIFY fontSizeSmallChanged FINAL)
    Q_PROPERTY(int fontSizeMedium READ fontSizeMedium NOTIFY fontSizeMediumChanged FINAL)
    Q_PROPERTY(int fontSizeLarge READ fontSizeLarge NOTIFY fontSizeLargeChanged FINAL)
    Q_PROPERTY(int fontSizeExtraLarge READ fontSizeExtraLarge NOTIFY fontSizeExtraLargeChanged FINAL)
    Q_PROPERTY(int fontSizeHuge READ fontSizeHuge NOTIFY fontSizeHugeChanged FINAL)

    // Geometry
    Q_PROPERTY(qreal pixelRatio READ pixelRatio NOTIFY pixelRatioChanged FINAL)
    Q_PROPERTY(qreal paddingSmall READ paddingSmall NOTIFY paddingSmallChanged FINAL)
    Q_PROPERTY(qreal paddingMedium READ paddingMedium NOTIFY paddingMediumChanged FINAL)
    Q_PROPERTY(qreal paddingLarge READ paddingLarge NOTIFY paddingLargeChanged FINAL)
    Q_PROPERTY(bool _phoneScreen READ phoneScreen NOTIFY _phoneScreenChanged FINAL)
    Q_PROPERTY(qreal _widthScale READ widthScale NOTIFY _widthScaleChanged FINAL)
    Q_PROPERTY(qreal horizontalPageMargin READ horizontalPageMargin NOTIFY horizontalPageMarginChanged FINAL)
    Q_PROPERTY(qreal itemSizeExtraSmall READ itemSizeExtraSmall NOTIFY itemSizeExtraSmallChanged FINAL)
    Q_PROPERTY(qreal itemSizeSmall READ itemSizeSmall NOTIFY itemSizeSmallChanged FINAL)
    Q_PROPERTY(qreal itemSizeMedium READ itemSizeMedium NOTIFY itemSizeMediumChanged FINAL)
    Q_PROPERTY(qreal itemSizeLarge READ itemSizeLarge NOTIFY itemSizeLargeChanged FINAL)
    Q_PROPERTY(qreal itemSizeExtraLarge READ itemSizeExtraLarge NOTIFY itemSizeExtraLargeChanged FINAL)
    Q_PROPERTY(qreal itemSizeHuge READ itemSizeHuge NOTIFY itemSizeHugeChanged FINAL)
    Q_PROPERTY(qreal iconSizeExtraSmall READ iconSizeExtraSmall NOTIFY iconSizeExtraSmallChanged FINAL)
    Q_PROPERTY(qreal iconSizeSmall READ iconSizeSmall NOTIFY iconSizeSmallChanged FINAL)
    Q_PROPERTY(qreal iconSizeSmallPlus READ iconSizeSmallPlus NOTIFY iconSizeSmallPlusChanged FINAL)
    Q_PROPERTY(qreal iconSizeMedium READ iconSizeMedium NOTIFY iconSizeMediumChanged FINAL)
    Q_PROPERTY(qreal iconSizeLarge READ iconSizeLarge NOTIFY iconSizeLargeChanged FINAL)
    Q_PROPERTY(qreal iconSizeExtraLarge READ iconSizeExtraLarge NOTIFY iconSizeExtraLargeChanged FINAL)
    Q_PROPERTY(qreal iconSizeLauncher READ iconSizeLauncher NOTIFY iconSizeLauncherChanged FINAL)
    // Follow the screen width on phones, like the page margin (measured: a
    // default Button is 316 px wide on a Jolla C2, 473 px on an Xperia XA2).
    Q_PROPERTY(qreal buttonWidthTiny READ buttonWidthTiny NOTIFY buttonWidthTinyChanged FINAL)
    Q_PROPERTY(qreal buttonWidthExtraSmall READ buttonWidthExtraSmall NOTIFY buttonWidthExtraSmallChanged FINAL)
    Q_PROPERTY(qreal buttonWidthSmall READ buttonWidthSmall NOTIFY buttonWidthSmallChanged FINAL)
    Q_PROPERTY(qreal buttonWidthMedium READ buttonWidthMedium NOTIFY buttonWidthMediumChanged FINAL)
    Q_PROPERTY(qreal buttonWidthLarge READ buttonWidthLarge NOTIFY buttonWidthLargeChanged FINAL)
    Q_PROPERTY(QSize coverSizeLarge READ coverSizeLarge NOTIFY coverSizeLargeChanged FINAL)
    Q_PROPERTY(QSize coverSizeSmall READ coverSizeSmall NOTIFY coverSizeSmallChanged FINAL)

    // Interaction
    Q_PROPERTY(qreal flickDeceleration READ flickDeceleration NOTIFY flickDecelerationChanged FINAL)
    Q_PROPERTY(qreal maximumFlickVelocity READ maximumFlickVelocity NOTIFY maximumFlickVelocityChanged FINAL)
    Q_PROPERTY(int startDragDistance READ startDragDistance NOTIFY startDragDistanceChanged FINAL)
    // Used by Silica's BSD QML (names from that QML; values are Keel's).
    Q_PROPERTY(int minimumPressHighlightTime READ minimumPressHighlightTime CONSTANT FINAL)
    Q_PROPERTY(qreal pageStackIndicatorWidth READ pageStackIndicatorWidth NOTIFY pageStackIndicatorWidthChanged FINAL)
    Q_PROPERTY(qreal _lineWidth READ lineWidth NOTIFY _lineWidthChanged FINAL)

    Q_PROPERTY(qreal opacityFaint READ opacityFaint CONSTANT FINAL)
    Q_PROPERTY(qreal opacityLow READ opacityLow CONSTANT FINAL)
    Q_PROPERTY(qreal opacityHigh READ opacityHigh CONSTANT FINAL)
    Q_PROPERTY(qreal opacityOverlay READ opacityOverlay CONSTANT FINAL)

    // Keel extension: the wallpaper the ambience uses, when forwarded.
    Q_PROPERTY(QString _backgroundImage READ backgroundImage NOTIFY _backgroundImageChanged FINAL)
    // Silica's ambience pattern and background material (Theme::patternImage,
    // Theme::backgroundMaterial; design/silica-spec/6-background-gpu.adoc, P3
    // Q8): KeyboardBackground's pattern image and its material name. From the
    // ambience's `pattern` and `material` when it has them; else Keel's glass
    // pattern (ambience/glass-pattern.png, GlassItem's default: Keel's theme
    // provider has no graphic-shader-texture) and "" (the glass).
    Q_PROPERTY(QUrl _patternImage READ patternImage NOTIFY patternImageChanged FINAL)
    Q_PROPERTY(QString _backgroundMaterial READ backgroundMaterial NOTIFY backgroundMaterialChanged FINAL)
    // Silica's ambience wallpaper filter name (Theme::wallpaperFilter;
    // 6-background-gpu.adoc section 9): the ambience's `filter` when it has
    // one, else "" (ApplicationWindow.background.filter then uses
    // "glassBlur").
    Q_PROPERTY(QString _wallpaperFilter READ wallpaperFilter NOTIFY wallpaperFilterChanged FINAL)
    // The colour over the app's wallpaper (B17 Q10, CORRECTED B18): no
    // ambience key, always the default for the colour scheme
    // (themerules.h). Read-only.
    Q_PROPERTY(QColor _wallpaperOverlayColor READ wallpaperOverlayColor NOTIFY wallpaperOverlayColorChanged FINAL)

public:
    enum ColorScheme { LightOnDark, DarkOnLight };
    Q_ENUM(ColorScheme)
    enum PresenceMode { PresenceAvailable, PresenceAway, PresenceBusy, PresenceOffline };
    Q_ENUM(PresenceMode)

    // Not default-constructible: QML creates it with create(), on its engine.
    explicit KeelTheme(QQmlEngine *engine, QObject *parent = nullptr);
    static KeelTheme *create(QQmlEngine *engine, QJSEngine *);

    int colorScheme() const { return m_colorScheme; }
    QColor highlightColor() const { return m_colors[0]; }
    QColor primaryColor() const { return m_colors[1]; }
    QColor secondaryColor() const { return m_colors[2]; }
    QColor secondaryHighlightColor() const { return m_colors[3]; }
    QColor highlightBackgroundColor() const { return m_colors[4]; }
    QColor highlightDimmerColor() const { return m_colors[5]; }
    QColor overlayBackgroundColor() const { return m_colors[6]; }
    QColor errorColor() const { return m_colors[7]; }
    // Transparent black on a dark ambience (measured on the phone), the
    // highlight on a light one, unless the ambience sets color/backgroundGlow
    // (3-look.adoc B18; Keel.Ambience resolves it).
    QColor backgroundGlowColor() const { return m_backgroundGlow; }
    // Silica's cover overlay: from the highlight's hue, by scheme (no
    // ambience key; colorrules.h).
    QColor coverOverlayColor() const { return keel::theme::coverOverlayColor(m_colorScheme, m_colors[0]); }
    QUrl backgroundImageUrl() const;
    QUrl homeBackgroundImage() const { return QUrl(); }
    qreal highlightBackgroundOpacity() const { return m_highlightBackgroundOpacity; }
    QColor lightPrimaryColor() const { return QColor(0xff, 0xff, 0xff, 0xff); }
    QColor lightSecondaryColor() const { return QColor(0xba, 0xba, 0xba); }
    QColor darkPrimaryColor() const { return QColor(0, 0, 0, 0xff); }
    QColor darkSecondaryColor() const { return QColor(0, 0, 0, 0x99); }

    QString fontFamily() const { return m_fontFamily; }
    QString fontFamilyHeading() const { return m_fontFamilyHeading; }
    qreal fontScale() const { return 1.0; }
    // Silica's: the base sizes scaled and rounded to even numbers.
    int fontSizeTinyBase() const { return static_cast<int>(evenScaled(20)); }
    int fontSizeExtraSmallBase() const { return static_cast<int>(evenScaled(24)); }
    int fontSizeSmallBase() const { return static_cast<int>(evenScaled(28)); }
    int fontSizeMediumBase() const { return static_cast<int>(evenScaled(32)); }
    int fontSizeLargeBase() const { return static_cast<int>(evenScaled(40)); }
    int fontSizeExtraLargeBase() const { return static_cast<int>(evenScaled(50)); }
    int fontSizeHugeBase() const { return static_cast<int>(evenScaled(64)); }
    // At the person's text size (Settings > Display > Text size), as Silica:
    // Keel.Ambience scales the Base sizes (plugin/src/config.rs).
    int fontSizeTiny() const { return m_fontSizes[0]; }
    int fontSizeExtraSmall() const { return m_fontSizes[1]; }
    int fontSizeSmall() const { return m_fontSizes[2]; }
    int fontSizeMedium() const { return m_fontSizes[3]; }
    int fontSizeLarge() const { return m_fontSizes[4]; }
    int fontSizeExtraLarge() const { return m_fontSizes[5]; }
    int fontSizeHuge() const { return m_fontSizes[6]; }

    qreal pixelRatio() const { return m_pixelRatio; }
    // Silica's: paddingSmall is 6 scaled (even), Medium and Large two and
    // four times it (10/20/40 at 1.5 and at 1.75).
    qreal paddingSmall() const { return evenScaled(6); }
    qreal paddingMedium() const { return 2 * paddingSmall(); }
    qreal paddingLarge() const { return 4 * paddingSmall(); }
    bool phoneScreen() const { return m_phoneScreen; }
    qreal widthScale() const { return m_phoneScreen ? qMax(1.0, m_screenWidth / 540) : m_pixelRatio; }
    qreal horizontalPageMargin() const
    {
        // Silica's: 24 px per 540 px of screen width on phones, even.
        return m_phoneScreen ? 2 * std::round(24 * m_screenWidth / 540 / 2) : 2 * paddingLarge();
    }
    qreal itemSizeExtraSmall() const { return measured() ? 106 : jsRound(70 * m_pixelRatio); }
    qreal itemSizeSmall() const { return jsRound(80 * m_pixelRatio); }
    qreal itemSizeMedium() const { return jsRound(100 * m_pixelRatio); }
    qreal itemSizeLarge() const { return measured() ? 166 : jsRound(110 * m_pixelRatio); }
    qreal itemSizeExtraLarge() const { return measured() ? 202 : jsRound(135 * m_pixelRatio); }
    qreal itemSizeHuge() const { return jsRound(180 * m_pixelRatio); }
    qreal iconSizeExtraSmall() const { return jsRound(24 * m_pixelRatio); }
    qreal iconSizeSmall() const { return jsRound(32 * m_pixelRatio); }
    qreal iconSizeSmallPlus() const { return jsRound(48 * m_pixelRatio); }
    qreal iconSizeMedium() const { return jsRound(64 * m_pixelRatio); }
    qreal iconSizeLarge() const { return jsRound(96 * m_pixelRatio); }
    qreal iconSizeExtraLarge() const { return jsRound(128 * m_pixelRatio); }
    qreal iconSizeLauncher() const { return measured() ? 128 : jsRound(86 * m_pixelRatio); }
    // Silica's: Tiny is itemSizeExtraSmall; on phones Small and ExtraSmall
    // share the width between the page margins in two and three (with
    // paddingLarge between them), Medium and Large are Small plus padding,
    // at least their defaults; elsewhere the defaults.
    qreal buttonWidthTiny() const { return itemSizeExtraSmall(); }
    qreal buttonWidthExtraSmall() const
    {
        return m_phoneScreen ? std::floor((buttonRoom() - 2 * paddingLarge()) / 3) : evenScaled(148);
    }
    qreal buttonWidthSmall() const
    {
        return m_phoneScreen ? std::floor((buttonRoom() - paddingLarge()) / 2) : evenScaled(234);
    }
    qreal buttonWidthMedium() const
    {
        return m_phoneScreen ? qMax(buttonWidthSmall() + 2 * paddingLarge(), evenScaled(292)) : evenScaled(292);
    }
    qreal buttonWidthLarge() const
    {
        return m_phoneScreen ? qMax(buttonWidthSmall() + 4 * paddingLarge(), evenScaled(444)) : evenScaled(444);
    }
    QSize coverSizeLarge() const { return coverSize(true); }
    QSize coverSizeSmall() const { return coverSize(false); }

    qreal flickDeceleration() const { return 1500 * m_pixelRatio; }
    // Jolla's 7500 per unit of pixel ratio (11250 measured at z1.5). Silica's
    // Theme.qml has 5000, which flicked a third slower than Jolla's apps on
    // every other ratio (Xperia 10 at 1.75, Jolla C2 at 1.0).
    qreal maximumFlickVelocity() const { return 7500 * m_pixelRatio; }
    int startDragDistance() const { return keel::theme::startDragDistance(m_pixelRatio); }
    int minimumPressHighlightTime() const { return 64; }
    // Silica's default 37, scaled like the other sizes.
    qreal pageStackIndicatorWidth() const { return evenScaled(37); }
    qreal lineWidth() const { return evenScaled(2); }

    qreal opacityFaint() const { return 0.2; }
    qreal opacityLow() const { return 0.4; }
    qreal opacityHigh() const { return 0.6; }
    qreal opacityOverlay() const { return 0.8; }

    QString backgroundImage() const { return m_backgroundImage; }
    QUrl patternImage() const;
    QString backgroundMaterial() const { return m_backgroundMaterial; }
    QString wallpaperFilter() const { return m_wallpaperFilter; }
    QColor wallpaperOverlayColor() const { return m_wallpaperOverlayColor; }

    // Methods
    Q_INVOKABLE qreal dp(qreal size) const { return size * m_pixelRatio; }
    Q_INVOKABLE QColor _toColor(const QVariant &color) const { return toColor(color); }
    // Typed (QColor, qreal, int) so that compiled QML calls them directly;
    // QML converts colour strings ("#rrggbb", names) to QColor arguments.
    Q_INVOKABLE QColor rgba(const QColor &color, qreal opacity) const;
    Q_INVOKABLE QColor rgba(const QColor &color) const { return orTransparent(color); }
    Q_INVOKABLE QString _colorString(const QVariant &color) const;
    Q_INVOKABLE QColor highlightFromColor(const QColor &color, int scheme) const;
    Q_INVOKABLE QColor highlightFromColor(const QColor &color) const
    {
        return highlightFromColor(color, m_colorScheme);
    }
    Q_INVOKABLE QColor secondaryHighlightFromColor(const QColor &color, int scheme) const;
    Q_INVOKABLE QColor secondaryHighlightFromColor(const QColor &color) const
    {
        return secondaryHighlightFromColor(color, m_colorScheme);
    }
    Q_INVOKABLE QColor highlightBackgroundFromColor(const QColor &color, int scheme) const;
    Q_INVOKABLE QColor highlightBackgroundFromColor(const QColor &color) const
    {
        return highlightBackgroundFromColor(color, m_colorScheme);
    }
    Q_INVOKABLE QColor highlightDimmerFromColor(const QColor &color, int scheme) const;
    Q_INVOKABLE QColor highlightDimmerFromColor(const QColor &color) const
    {
        return highlightDimmerFromColor(color, m_colorScheme);
    }
    // Styled text with every case-insensitive match of pattern coloured, and
    // the rest of the text escaped.
    Q_INVOKABLE QString highlightText(const QVariant &text, const QVariant &pattern,
                                      const QVariant &color = QVariant()) const;
    Q_INVOKABLE QString iconForMimeType(const QVariant &mimeType) const;
    Q_INVOKABLE QString presenceColor(int presenceMode) const;

signals:
    // One per property, as Theme.qml had (apps connect to them).
    void colorSchemeChanged();
    void highlightColorChanged();
    void primaryColorChanged();
    void secondaryColorChanged();
    void secondaryHighlightColorChanged();
    void highlightBackgroundColorChanged();
    void highlightDimmerColorChanged();
    void overlayBackgroundColorChanged();
    void errorColorChanged();
    void backgroundGlowColorChanged();
    void coverOverlayColorChanged();
    void backgroundImageChanged();
    void homeBackgroundImageChanged();
    void highlightBackgroundOpacityChanged();
    void fontFamilyChanged();
    void fontFamilyHeadingChanged();
    void fontSizeTinyBaseChanged();
    void fontSizeExtraSmallBaseChanged();
    void fontSizeSmallBaseChanged();
    void fontSizeMediumBaseChanged();
    void fontSizeLargeBaseChanged();
    void fontSizeExtraLargeBaseChanged();
    void fontSizeHugeBaseChanged();
    void fontSizeTinyChanged();
    void fontSizeExtraSmallChanged();
    void fontSizeSmallChanged();
    void fontSizeMediumChanged();
    void fontSizeLargeChanged();
    void fontSizeExtraLargeChanged();
    void fontSizeHugeChanged();
    void pixelRatioChanged();
    void paddingSmallChanged();
    void paddingMediumChanged();
    void paddingLargeChanged();
    void _phoneScreenChanged();
    void _widthScaleChanged();
    void horizontalPageMarginChanged();
    void itemSizeExtraSmallChanged();
    void itemSizeSmallChanged();
    void itemSizeMediumChanged();
    void itemSizeLargeChanged();
    void itemSizeExtraLargeChanged();
    void itemSizeHugeChanged();
    void iconSizeExtraSmallChanged();
    void iconSizeSmallChanged();
    void iconSizeSmallPlusChanged();
    void iconSizeMediumChanged();
    void iconSizeLargeChanged();
    void iconSizeExtraLargeChanged();
    void iconSizeLauncherChanged();
    void buttonWidthTinyChanged();
    void buttonWidthExtraSmallChanged();
    void buttonWidthSmallChanged();
    void buttonWidthMediumChanged();
    void buttonWidthLargeChanged();
    void coverSizeLargeChanged();
    void coverSizeSmallChanged();
    void flickDecelerationChanged();
    void maximumFlickVelocityChanged();
    void startDragDistanceChanged();
    void pageStackIndicatorWidthChanged();
    void _lineWidthChanged();
    void _backgroundImageChanged();
    void patternImageChanged();
    void backgroundMaterialChanged();
    void wallpaperFilterChanged();
    void wallpaperOverlayColorChanged();

private:
    // JavaScript's Math.round for the values Theme.qml computed with it.
    static int jsRound(qreal v) { return static_cast<int>(std::floor(v + 0.5)); }
    // Silica's scaled sizes: v times pixelRatio rounded to an even number,
    // unrounded at ratio 1.
    qreal evenScaled(qreal v) const { return m_pixelRatio == 1.0 ? v : 2 * std::round(v * m_pixelRatio / 2); }
    static QColor toColor(const QVariant &color);
    bool measured() const { return m_pixelRatio == 1.5; }
    // The screen width between the page margins.
    qreal buttonRoom() const { return m_screenWidth - 2 * horizontalPageMargin(); }
    // Silica's cover sizes (theme.cpp).
    QSize coverSize(bool large) const;
    // An unset colour (QML's undefined or null) as transparent, as before.
    static QColor orTransparent(const QColor &c) { return c.isValid() ? c : QColor(Qt::transparent); }
    QColor fromColor(const char *method, const QColor &color, int scheme) const;
    // Finds Keel.Ambience and Keel.Shell.
    void attach();
    QObject *singleton(const char *name) const;
    // Reads the ambience and the screen into the members; emits every
    // property's change signal when anything differs (an ambience or screen
    // change, both rare).
    Q_SLOT void update();
    void emitChanged();

    QPointer<QQmlEngine> m_engine;
    QPointer<QObject> m_ambience;
    // The primary screen (KeelScreen's metrics: short side, size category).
    void trackScreen(QScreen *screen);
    static int screenWidth(const QScreen *screen);
    static bool phoneSized(const QScreen *screen);
    QPointer<QScreen> m_screen;
    bool m_shellPhone = false;

    QColor m_colors[8];
    QColor m_backgroundGlow = QColor(0, 0, 0, 0);
    int m_colorScheme = LightOnDark;
    qreal m_highlightBackgroundOpacity = 0.3;  // Silica's, without an ambience
    QString m_fontFamily;
    QString m_fontFamilyHeading;
    QString m_backgroundImage;
    QUrl m_patternImage;  // the ambience's; empty: Keel's glass pattern
    QString m_backgroundMaterial;
    QString m_wallpaperFilter;
    QColor m_wallpaperOverlayColor = QColor(0, 0, 0, 153);
    qreal m_pixelRatio = 1.0;
    int m_fontSizes[7] = {};
    bool m_phoneScreen = true;
    qreal m_screenWidth = 540;
};

#endif
