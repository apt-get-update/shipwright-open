// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

#include "themeimageprovider.h"

#include "keeldconf.h"

#include <QtQuick/private/qquickimage_p.h>
#include <QtQuick/private/qquickimage_p_p.h>
#include <QtQuick/private/qquickitem_p.h>
#include <QtQuick/private/qsgplaintexture_p.h>
#include <QtQuick/private/qsgsoftwarepixmaptexture_p.h>
#include <qpa/qplatformpixmap.h>

#include <QConicalGradient>
#include <QPen>

#include <QColor>
#include <QDir>
#include <QFileInfo>
#include <QHash>
#include <QImageReader>
#include <QLoggingCategory>
#include <QPainter>
#include <QPixmap>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QSGTexture>

Q_LOGGING_CATEGORY(lcKeelIcons, "keel.icons")

// A texture provider: the engine keeps each icon's factory in its pixmap
// cache, and the provider re-fills the textures made from it.
KeelThemeImageProvider::KeelThemeImageProvider()
    : QQuickImageProvider(QQuickImageProvider::Texture)
{
    bool ok = false;
    double ratio = qEnvironmentVariable("KEEL_THEME_PIXEL_RATIO").toDouble(&ok);
    // The phone's ratio from the start, so that the first icons are looked up
    // in the right z<ratio> directory before Keel.Ambience exists (the
    // directories differ per ratio: z1.0 has no camera icons on a z1.5
    // phone).
    if (!ok)
        ratio = keel::dconf::read(QStringLiteral("/desktop/sailfish/silica/theme_pixel_ratio")).toDouble(&ok);
    setPixelRatio(ok ? ratio : 1.0);
}

static QString ratioDir(double ratio)
{
    if (ratio <= 0)
        ratio = 1.0;
    // "1.0", "1.25", "1.5", "1.75", "2.0": the theme's z<ratio> directories.
    QString s = QString::number(ratio, 'f', 2);
    if (s.endsWith(QLatin1Char('0')))
        s.chop(1);
    return QStringLiteral("z") + s;
}

QString KeelThemeImageProvider::themeRoot()
{
    const QString root = qEnvironmentVariable("KEEL_THEME_ROOT");
    return root.isEmpty() ? QStringLiteral("/usr/share/themes/sailfish-default") : root;
}

QStringList KeelThemeImageProvider::searchDirectories() const
{
    QStringList dirs;
    const QString extra = qEnvironmentVariable("KEEL_THEME_ICON_DIRS");
    for (const QString &d : extra.split(QLatin1Char(':'), Qt::SkipEmptyParts))
        dirs << d;
    const QString z = ratioDir(m_ratio.load());
    const QString root = themeRoot();
    // As in Silica: icons-monochrome before icons.
    dirs << QStringLiteral("%1/silica/%2/icons-monochrome").arg(root, z)
         << QStringLiteral("%1/silica/%2/icons").arg(root, z)
         << QStringLiteral("%1/meegotouch/%2/icons").arg(root, z)
         << QStringLiteral("/usr/share/icons/hicolor/scalable/apps")
         << QStringLiteral("/usr/share/icons/hicolor/128x128/apps");
    return dirs;
}

// The glass pattern tile (look spec, Theme.patternImage default; background
// spec, Differences 24/12): Silica serves it from the theme's unscaled
// silica/icons folder (16 x 16 whatever the pixel ratio). Hosts without the
// Sailfish theme get Keel's tile of the same statistics, from the Silica
// plugin's resources.
QString KeelThemeImageProvider::findPatternTile() const
{
    static const QString file = QStringLiteral("graphic-shader-texture.png");
    QStringList dirs;
    const QString extra = qEnvironmentVariable("KEEL_THEME_ICON_DIRS");
    for (const QString &d : extra.split(QLatin1Char(':'), Qt::SkipEmptyParts))
        dirs << d;
    dirs << themeRoot() + QStringLiteral("/silica/icons");
    for (const QString &dir : std::as_const(dirs)) {
        const QString path = dir + QLatin1Char('/') + file;
        if (QFileInfo::exists(path))
            return path;
    }
    const QString keel = QStringLiteral(":/qt/qml/Sailfish/Silica/ambience/glass-pattern.png");
    return QFileInfo::exists(keel) ? keel : QString();
}

QString KeelThemeImageProvider::findIcon(const QString &name) const
{
    if (name.isEmpty() || name.contains(QLatin1String("..")))
        return QString();
    if (name == QLatin1String("graphic-shader-texture"))
        return findPatternTile();
    for (const QString &dir : searchDirectories()) {
        for (const char *ext : {".png", ".svg"}) {
            const QString path = dir + QLatin1Char('/') + name + QLatin1String(ext);
            if (QFileInfo::exists(path))
                return path;
        }
    }
    return QString();
}

QString KeelThemeImageProvider::resolveAlias(const QString &name) const
{
    if (!findIcon(name).isEmpty())
        return name;
    // Sailfish themes ship some icons (file types, weather) only as colour
    // scheme variants: <name>-dark for a dark ambience, <name>-light for a
    // light one.
    const auto variant = [this](const QString &n) -> QString {
        const QString v = n + (m_lightScheme.load() ? QStringLiteral("-light") : QStringLiteral("-dark"));
        return findIcon(v).isEmpty() ? QString() : v;
    };
    QString v = variant(name);
    if (!v.isEmpty())
        return v;
    // Icons that a theme lacks, mapped to icons it has, so a file picker or
    // an attachment never shows a blank (Keel's choice of substitutes).
    static const struct { const char *name; const char *fallback; } kAliases[] = {
        { "icon-m-file-pdf", "icon-m-file-document" },
        { "icon-m-file-formatted", "icon-m-file-document" },
        { "icon-m-file-note", "icon-m-file-document" },
        { "icon-m-file-spreadsheet", "icon-m-file-document" },
        { "icon-m-file-presentation", "icon-m-file-document" },
        { "icon-m-file-document", "icon-m-file-other" },
        { "icon-m-file-other", "icon-m-document" },
        { "icon-m-file-archive", "icon-m-file-compressed" },
        { "icon-m-file-compressed", "icon-m-file-other" },
        { "icon-m-file-image", "icon-m-image" },
        { "icon-m-file-audio", "icon-m-music" },
        { "icon-m-file-video", "icon-m-video" },
        { "icon-m-file-folder", "icon-m-folder" },
        { "icon-l-video", "icon-m-video" },
        { "icon-l-image", "icon-m-image" },
        { "icon-l-document", "icon-m-document" },
        { "icon-l-music", "icon-m-music" },
    };
    QString current = name;
    // Follow the chain (a substitute may itself be missing), a few hops.
    for (int hop = 0; hop < 4; ++hop) {
        QString next;
        for (const auto &a : kAliases) {
            if (current == QLatin1String(a.name)) {
                next = QLatin1String(a.fallback);
                break;
            }
        }
        if (next.isEmpty())
            return name;
        if (!findIcon(next).isEmpty())
            return next;
        v = variant(next);
        if (!v.isEmpty())
            return v;
        current = next;
    }
    return name;
}

bool KeelThemeImageProvider::isMonochromePath(const QString &path)
{
    // As in Silica the folder alone decides (no pixel test): a grey icon in
    // icons/ is full colour. Keel's stand-ins (no path) are drawn white, as
    // the theme's monochrome icons.
    return path.isEmpty() || QFileInfo(path).dir().dirName() == QLatin1String("icons-monochrome");
}

QImage KeelThemeImageProvider::standIn(const QString &name) const
{
    // Keel's Theme base sizes (plugin/cpp/theme.h) at pixelRatio 1.0.
    static const struct { const char *prefix; int size; } kIconSizes[] = {
        { "icon-xs-", 24 }, { "icon-splus-", 48 }, { "icon-s-", 32 }, { "icon-m-", 64 },
        { "icon-l-", 96 }, { "icon-launcher", 86 }, { "icon-cover-", 32 },
    };
    static const struct { const char *suffix; int size; } kBusySizes[] = {
        { "extra-small", 24 }, { "small", 32 }, { "medium", 64 }, { "large", 96 },
    };
    const QString busy = QStringLiteral("graphic-busyindicator-");
    if (name.startsWith(busy)) {
        const QString which = name.mid(busy.size());
        for (const auto &b : kBusySizes) {
            if (which == QLatin1String(b.suffix)) {
                const int px = qRound(b.size * m_ratio.load());
                QImage img(px, px, QImage::Format_ARGB32_Premultiplied);
                img.fill(Qt::transparent);
                QPainter p(&img);
                p.setRenderHint(QPainter::Antialiasing);
                const qreal pen = qMax<qreal>(1.5, px / 16.0);
                const QRectF r(pen, pen, px - 2 * pen, px - 2 * pen);
                // A ring that fades out over three quarters of a turn.
                QConicalGradient g(r.center(), 90);
                g.setColorAt(0.0, QColor(255, 255, 255, 255));
                g.setColorAt(0.75, QColor(255, 255, 255, 0));
                g.setColorAt(1.0, QColor(255, 255, 255, 0));
                p.setPen(QPen(QBrush(g), pen, Qt::SolidLine, Qt::RoundCap));
                p.drawArc(r, 90 * 16, 270 * 16);
                return img;
            }
        }
        return QImage();
    }
    for (const auto &s : kIconSizes) {
        if (name.startsWith(QLatin1String(s.prefix))) {
            const int px = qRound(s.size * m_ratio.load());
            QImage img(px, px, QImage::Format_ARGB32_Premultiplied);
            img.fill(Qt::transparent);
            return img;
        }
    }
    return QImage();
}

std::shared_ptr<KeelThemeIconSource> KeelThemeImageProvider::load(const QString &id, const QSize &requestedSize)
{
    QString name = id;
    QColor color;
    bool grayscaleOnly = false;
    const int q = id.indexOf(QLatin1Char('?'));
    if (q >= 0) {
        name = id.left(q);
        QStringList args = id.mid(q + 1).split(QLatin1Char('&'));
        // As in Silica: "?<colour>&grayscale_only" leaves full-colour icons
        // (not from icons-monochrome) as they are.
        color = QColor(args.takeFirst());
        grayscaleOnly = args.contains(QLatin1String("grayscale_only"));
    }

    QImage image;
    const QString resolved = resolveAlias(name);
    const QString path = findIcon(resolved);
    if (!path.isEmpty()) {
        QImageReader reader(path);
        if (requestedSize.isValid() && requestedSize.width() > 0 && requestedSize.height() > 0)
            reader.setScaledSize(requestedSize);
        image = reader.read();
        // A substitute of another size class (icon-l-video drawn with
        // icon-m-video) is scaled to the size asked for.
        if (!image.isNull() && resolved != name && !requestedSize.isValid()) {
            const QImage want = standIn(name);
            if (!want.isNull() && want.size() != image.size())
                image = image.scaled(want.size(), Qt::KeepAspectRatio, Qt::SmoothTransformation);
        }
    }
    if (image.isNull()) {
        {
            QMutexLocker lock(&m_mutex);
            if (!m_warned.contains(name)) {
                m_warned.insert(name);
                qCInfo(lcKeelIcons) << "theme icon not found:" << name;
            }
        }
        image = standIn(name);
        if (image.isNull()) {
            const int w = requestedSize.width() > 0 ? requestedSize.width() : 1;
            const int h = requestedSize.height() > 0 ? requestedSize.height() : 1;
            image = QImage(w, h, QImage::Format_ARGB32_Premultiplied);
            image.fill(Qt::transparent);
        } else if (requestedSize.width() > 0 && requestedSize.height() > 0) {
            image = image.scaled(requestedSize, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        }
    }
    return std::make_shared<KeelThemeIconSource>(path, image, color, grayscaleOnly);
}

QQuickTextureFactory *KeelThemeImageProvider::requestTexture(const QString &id, QSize *size,
                                                             const QSize &requestedSize)
{
    auto *factory = new KeelThemeIconFactory(load(id, requestedSize));
    if (size)
        *size = factory->textureSize();
    return factory;
}

QImage KeelThemeImageProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QImage image = load(id, requestedSize)->fill(primaryColor());
    if (size)
        *size = image.size();
    return image;
}

// ---------------------------------------------------------------------------
// The primary colour and its generation, process-wide (as Silica's counter).

namespace {

QMutex g_primaryLock;
QColor g_primary(Qt::white);
std::atomic<int> g_generation { 0 };

// The textures handed out, per window, to re-fill in place at the window's
// next sync after the primary colour changed.
struct IconTexture
{
    QSGTexture *texture = nullptr;
    std::shared_ptr<KeelThemeIconSource> source;
    bool software = false;
    // Software scene graph: the texture's pixmap (a QPixmap copy shares its
    // platform pixmap, so drawing into that buffer is drawing into the
    // texture the Image's node shows).
    QPixmap pixmap;
};

struct WindowIcons
{
    QList<IconTexture> textures;
    bool dirty = false;
};

class IconRegistry
{
public:
    static IconRegistry &instance()
    {
        static IconRegistry registry;
        return registry;
    }

    // Render thread (the GUI thread on the software scene graph), from
    // createTexture().
    void add(QQuickWindow *window, QSGTexture *texture, const std::shared_ptr<KeelThemeIconSource> &source,
             bool software)
    {
        IconTexture entry;
        entry.texture = texture;
        entry.source = source;
        entry.software = software;
        if (software)
            entry.pixmap = static_cast<QSGSoftwarePixmapTexture *>(texture)->pixmap();
        bool first = false;
        {
            QMutexLocker lock(&m_lock);
            first = !m_windows.contains(window);
            m_windows[window].textures.append(entry);
        }
        if (first) {
            // At the sync the GUI thread is blocked: the textures are the
            // render thread's to change.
            QObject::connect(window, &QQuickWindow::beforeSynchronizing, window,
                             [window] { IconRegistry::instance().sync(window); }, Qt::DirectConnection);
            QObject::connect(window, &QObject::destroyed, [this, window] {
                QMutexLocker lock(&m_lock);
                m_windows.remove(window);
            });
        }
        QObject::connect(texture, &QObject::destroyed, [this, window, texture] {
            QMutexLocker lock(&m_lock);
            auto it = m_windows.find(window);
            if (it == m_windows.end())
                return;
            it->textures.removeIf([texture](const IconTexture &e) { return e.texture == texture; });
        });
    }

    // GUI thread: every window with icon textures re-fills them at its
    // next sync.
    QList<QQuickWindow *> markDirty()
    {
        QMutexLocker lock(&m_lock);
        for (WindowIcons &w : m_windows)
            w.dirty = true;
        return m_windows.keys();
    }

    void sync(QQuickWindow *window)
    {
        QList<IconTexture> textures;
        {
            QMutexLocker lock(&m_lock);
            auto it = m_windows.find(window);
            if (it == m_windows.end() || !it->dirty)
                return;
            it->dirty = false;
            textures = it->textures;
        }
        const QColor primary = KeelThemeImageProvider::primaryColor();
        for (IconTexture &e : textures) {
            const QImage image = e.source->fill(primary);
            if (!e.software) {
                // Uploaded when the material next commits the texture.
                static_cast<QSGPlainTexture *>(e.texture)->setImage(image);
                continue;
            }
            QPlatformPixmap *data = e.pixmap.handle();
            QImage *buffer = data ? data->buffer() : nullptr;
            if (!buffer || buffer->size() != image.size())
                continue;
            QPainter p(buffer);
            p.setCompositionMode(QPainter::CompositionMode_Source);
            p.drawImage(0, 0, image);
        }
    }

private:
    QMutex m_lock;
    QHash<QQuickWindow *, WindowIcons> m_windows;
};

// Theme icon Images repaint with their (re-filled) texture: the node takes
// the texture again, which marks it dirty (the software scene graph paints
// only dirty nodes).
void touchThemeImages(QQuickItem *item)
{
    if (auto *image = qobject_cast<QQuickImage *>(item)) {
        const QUrl url = image->source();
        if (url.scheme() == QLatin1String("image") && url.host() == QLatin1String("theme")) {
            static_cast<QQuickImagePrivate *>(QQuickItemPrivate::get(image))->pixmapChanged = true;
            image->update();
        }
    }
    const QList<QQuickItem *> children = item->childItems();
    for (QQuickItem *child : children)
        touchThemeImages(child);
}

} // namespace

void KeelThemeImageProvider::setPrimaryColor(const QColor &color)
{
    {
        QMutexLocker lock(&g_primaryLock);
        if (!color.isValid() || g_primary == color)
            return;
        g_primary = color;
        ++g_generation;
    }
    const QList<QQuickWindow *> windows = IconRegistry::instance().markDirty();
    for (QQuickWindow *window : windows) {
        touchThemeImages(window->contentItem());
        window->update();
    }
}

QColor KeelThemeImageProvider::primaryColor()
{
    QMutexLocker lock(&g_primaryLock);
    return g_primary;
}

int KeelThemeImageProvider::generation()
{
    return g_generation.load();
}

// ---------------------------------------------------------------------------

KeelThemeIconSource::KeelThemeIconSource(const QString &path, const QImage &untinted, const QColor &color,
                                         bool grayscaleOnly)
    : m_path(path)
    , m_color(color)
    , m_grayscaleOnly(grayscaleOnly)
    , m_monochrome(KeelThemeImageProvider::isMonochromePath(path))
    , m_untinted(untinted)
{
}

// As in Silica: without a colour, a monochrome icon takes the primary
// colour and a full-colour one stays as it is; with one, any icon takes it
// unless grayscale_only spares a full-colour icon.
QImage KeelThemeIconSource::fill(const QColor &primary) const
{
    QColor tint;
    if (!m_color.isValid())
        tint = m_monochrome ? primary : QColor();
    else if (!m_grayscaleOnly || m_monochrome)
        tint = m_color;
    QImage image;
    {
        QMutexLocker lock(&m_mutex);
        // A copy of its own: a texture may be drawn into later.
        image = m_untinted.convertToFormat(QImage::Format_ARGB32_Premultiplied).copy();
    }
    if (tint.isValid() && !image.isNull()) {
        QPainter p(&image);
        p.setCompositionMode(QPainter::CompositionMode_SourceIn);
        p.fillRect(image.rect(), tint);
    }
    return image;
}

void KeelThemeIconSource::reload()
{
    if (m_path.isEmpty())
        return;
    QSize size;
    {
        QMutexLocker lock(&m_mutex);
        size = m_untinted.size();
    }
    QImageReader reader(m_path);
    if (size.isValid())
        reader.setScaledSize(size);
    const QImage image = reader.read();
    if (image.isNull())
        return;
    QMutexLocker lock(&m_mutex);
    m_untinted = image;
}

KeelThemeIconFactory::KeelThemeIconFactory(std::shared_ptr<KeelThemeIconSource> source)
    : m_source(std::move(source))
{
    m_generation = KeelThemeImageProvider::generation();
    m_image = m_source->fill(KeelThemeImageProvider::primaryColor());
}

// As in Silica: a factory made before the primary colour changed reads and
// tints its file again when it is used after the change.
QImage KeelThemeIconFactory::current() const
{
    QMutexLocker lock(&m_mutex);
    const int generation = KeelThemeImageProvider::generation();
    if (generation != m_generation) {
        m_source->reload();
        m_image = m_source->fill(KeelThemeImageProvider::primaryColor());
        m_generation = generation;
    }
    return m_image;
}

QSGTexture *KeelThemeIconFactory::createTexture(QQuickWindow *window) const
{
    const QImage image = current();
    const bool software = window->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    QSGTexture *texture = nullptr;
    if (software) {
        texture = window->createTextureFromImage(image);
    } else {
        // Not an atlas texture: one of its own, re-filled in place.
        auto *plain = new QSGPlainTexture;
        plain->setImage(image);
        texture = plain;
    }
    if (texture)
        IconRegistry::instance().add(window, texture, m_source, software);
    return texture;
}

QSize KeelThemeIconFactory::textureSize() const
{
    QMutexLocker lock(&m_mutex);
    return m_image.size();
}

int KeelThemeIconFactory::textureByteCount() const
{
    QMutexLocker lock(&m_mutex);
    return int(m_image.sizeInBytes());
}

QImage KeelThemeIconFactory::image() const
{
    return current();
}
