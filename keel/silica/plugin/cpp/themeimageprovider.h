// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// "image://theme/<name>[?<color>[&grayscale_only]]" provider, as in Silica
// (Theme docs, "Icon usage"; look spec, HighlightImageBase B16 Q4 and B18):
//   - an icon from an icons-monochrome directory requested without a colour
//     is drawn in the ambience's primary colour (white on a dark ambience,
//     dark on a light one); a full-colour icon without a colour as it is;
//   - "?<color>" recolours any icon, "?<color>&grayscale_only" only those
//     from an icons-monochrome directory (the folder alone decides, no pixel
//     test: a grey icon in icons/ is full colour).
// The colour is not in the URL, so the URL stays the pixmap cache's key and
// the cache is never bypassed. The primary colour is read when the icon is
// filled: setPrimaryColor() (the plugin follows Keel.Ambience.primaryColor)
// bumps a process-wide generation; a texture factory of an older generation
// re-reads and re-tints its file when it is turned into a texture, and every
// texture already handed out is re-filled in place at the window's next
// sync, so shown Images change colour on the next frame without a new
// request or a source change. Keel difference: one texture per icon, not
// Silica's per-window icon atlas (the same pixels on screen).
//
// Clean-room. Lookup order for <name>.png / <name>.svg:
//   1. every directory in KEEL_THEME_ICON_DIRS (colon-separated)
//   2. /usr/share/themes/sailfish-default/silica/z<ratio>/icons-monochrome
//      (Sailfish OS 4/5 keep most icon-* there; first, as in Silica), then
//      .../icons
//   3. /usr/share/themes/sailfish-default/meegotouch/z<ratio>/icons
//   4. the freedesktop hicolor theme under /usr/share/icons
// where <ratio> is Theme.pixelRatio formatted like "1.0", "1.5", "2.0".
// graphic-shader-texture (the glass pattern tile, Theme._patternImage's
// default) is taken, after KEEL_THEME_ICON_DIRS, from the theme's unscaled
// /usr/share/themes/sailfish-default/silica/icons, as in Silica; without one
// there, Keel's own tile of the same statistics (ambience/glass-pattern.png,
// 16 x 16, white, mean alpha 0.166). KEEL_THEME_ROOT replaces
// /usr/share/themes/sailfish-default (tests). If
// nothing is found Keel draws a stand-in, so apps keep working without the
// Sailfish icon theme (and log one message per missing name): a transparent
// image as large as the icon's size class (icon-xs/s/splus/m/l, launcher),
// a busy-indicator ring for graphic-busyindicator-*, otherwise a transparent
// image of the requested size. Sizes are Keel's Theme base sizes times
// setPixelRatio(). Stand-ins count as monochrome (they are drawn white).
#ifndef KEEL_THEMEIMAGEPROVIDER_H
#define KEEL_THEMEIMAGEPROVIDER_H

#include <QColor>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>
#include <QQuickTextureFactory>
#include <QSet>
#include <QStringList>

#include <atomic>
#include <memory>

// One requested icon: where it came from, its untinted pixels and the rule
// its colour follows. Shared by the texture factory and the textures it
// made, so a texture can be re-filled after its factory is gone.
class KeelThemeIconSource
{
public:
    KeelThemeIconSource(const QString &path, const QImage &untinted, const QColor &color, bool grayscaleOnly);

    // The pixels with the rule applied for this primary colour.
    QImage fill(const QColor &primary) const;
    // Read the file again (when it has one), at the size it had.
    void reload();
    bool isMonochrome() const { return m_monochrome; }

private:
    const QString m_path;
    const QColor m_color; // the "?<color>", invalid without one
    const bool m_grayscaleOnly;
    const bool m_monochrome;
    mutable QMutex m_mutex;
    QImage m_untinted;
};

// What the provider hands to the engine (the pixmap cache keeps it).
class KeelThemeIconFactory : public QQuickTextureFactory
{
public:
    explicit KeelThemeIconFactory(std::shared_ptr<KeelThemeIconSource> source);

    QSGTexture *createTexture(QQuickWindow *window) const override;
    QSize textureSize() const override;
    int textureByteCount() const override;
    // The pixels of the current generation (filled again when the primary
    // colour changed since).
    QImage image() const override;

private:
    QImage current() const;

    std::shared_ptr<KeelThemeIconSource> m_source;
    mutable QMutex m_mutex;
    mutable QImage m_image;
    mutable int m_generation = -1;
};

class KeelThemeImageProvider : public QQuickImageProvider
{
public:
    KeelThemeImageProvider();

    QQuickTextureFactory *requestTexture(const QString &id, QSize *size, const QSize &requestedSize) override;
    // The same icon as pixels (tests; the engine asks for textures).
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

    // The ambience's primary colour, process-wide (white until the plugin
    // has Keel.Ambience). A change bumps the generation and re-fills every
    // icon texture handed out, at each window's next sync.
    static void setPrimaryColor(const QColor &color);
    static QColor primaryColor();
    static int generation();

    // Exposed for tests.
    QStringList searchDirectories() const;
    QString findIcon(const QString &name) const;
    // The theme's pixel ratio: stand-in sizes and the z<ratio> directories.
    // The plugin follows Keel.Ambience's (dconf's theme_pixel_ratio on a
    // phone); KEEL_THEME_PIXEL_RATIO until then.
    void setPixelRatio(qreal ratio) { m_ratio.store(ratio > 0 ? ratio : 1.0); }
    qreal pixelRatio() const { return m_ratio.load(); }
    // The ambience's colour scheme (Keel.Ambience.colorScheme), followed by
    // the plugin; requests come from image loader threads.
    void setLightScheme(bool light) { m_lightScheme.store(light); }
    // <name>; else its colour scheme variant (<name>-dark in a dark
    // ambience, <name>-light in a light one); else the icon Keel substitutes
    // when the theme lacks <name> (icon-l-video -> icon-m-video, ...).
    QString resolveAlias(const QString &name) const;
    // Whether the icon at path is one of the theme's monochrome icons (it is
    // in an icons-monochrome directory; an empty path: Keel's stand-in).
    static bool isMonochromePath(const QString &path);
    // The stand-in for a missing <name> (null: none, use the requested size).
    QImage standIn(const QString &name) const;
    // The Sailfish theme's folder: KEEL_THEME_ROOT, else
    // /usr/share/themes/sailfish-default.
    static QString themeRoot();

private:
    // graphic-shader-texture's file (see the lookup above), or empty.
    QString findPatternTile() const;

    std::shared_ptr<KeelThemeIconSource> load(const QString &id, const QSize &requestedSize);

    QMutex m_mutex;
    QSet<QString> m_warned;
    std::atomic<double> m_ratio { 1.0 };
    std::atomic<bool> m_lightScheme { false };
};

#endif // KEEL_THEMEIMAGEPROVIDER_H
