// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Images and textures shared by every item that draws the same file: one
// decoded QImage per file and format for the process (QImage is implicitly
// shared, so every item holds the same pixels), and one scene-graph texture
// per window and key. Before, each GlassItem decoded the theme pattern and
// uploaded a texture of its own, and so did each OverlayGradient with its
// noise; a texture per item also kept two items from batching (their
// materials compare by texture pointer).
//
// Lifetimes: the image cache keeps at most kImageCacheBytes of pixels, the
// least recently used going first; a failed load is not kept (a file that
// appears later loads then). A texture lives as long as a node holds its
// shared_ptr: the scene graph deletes its nodes on the render thread, with
// its RHI still there, when the window goes or its scene graph is
// invalidated, and the last node frees the texture. The cache only keeps a
// weak_ptr, so it never outlives the RHI that made the texture.
#ifndef KEEL_SHAREDIMAGE_H
#define KEEL_SHAREDIMAGE_H

#include <QCache>
#include <QHash>
#include <QImage>
#include <QMutex>
#include <QPair>
#include <QQuickWindow>
#include <QSGTexture>
#include <QString>

#include <memory>

namespace keel::shared {

inline constexpr qsizetype kImageCacheBytes = 16 * 1024 * 1024;

// The image in `file` (a local path or ":/" resource), converted to
// `format`; null when it does not load.
inline QImage image(const QString &file, QImage::Format format)
{
    if (file.isEmpty())
        return {};
    struct Cache {
        QMutex mutex;
        // Cost in KiB: QCache counts in int.
        QCache<QPair<QString, int>, QImage> images { int(kImageCacheBytes / 1024) };
    };
    static Cache cache;
    const QPair<QString, int> key(file, int(format));
    {
        QMutexLocker lock(&cache.mutex);
        if (const QImage *hit = cache.images.object(key))
            return *hit;
    }
    QImage decoded;
    if (!decoded.load(file))
        return {};
    decoded = decoded.convertToFormat(format);
    QMutexLocker lock(&cache.mutex);
    // Another thread may have decoded it meanwhile: keep the first.
    if (const QImage *hit = cache.images.object(key))
        return *hit;
    cache.images.insert(key, new QImage(decoded), int(qMax<qsizetype>(1, decoded.sizeInBytes() / 1024)));
    return decoded;
}

// The window's texture for `key`, made from `image` by the first caller
// (then `setup` runs on it once: filtering, wrap modes). Call on the render
// thread, from updatePaintNode(); keep the result in the node.
inline std::shared_ptr<QSGTexture> texture(QQuickWindow *window, const QString &key, const QImage &image,
                                           void (*setup)(QSGTexture *))
{
    if (!window || image.isNull())
        return {};
    struct Cache {
        QMutex mutex;
        QHash<QPair<const QQuickWindow *, QString>, std::weak_ptr<QSGTexture>> textures;
    };
    static Cache cache;
    const QPair<const QQuickWindow *, QString> id(window, key);
    QMutexLocker lock(&cache.mutex);
    if (std::shared_ptr<QSGTexture> live = cache.textures.value(id).lock())
        return live;
    // Drop what the nodes have freed (a window gone, a scene graph reset).
    for (auto it = cache.textures.begin(); it != cache.textures.end();) {
        if (it->expired())
            it = cache.textures.erase(it);
        else
            ++it;
    }
    std::shared_ptr<QSGTexture> made(window->createTextureFromImage(image));
    if (!made)
        return {};
    if (setup)
        setup(made.get());
    cache.textures.insert(id, made);
    return made;
}

} // namespace keel::shared

#endif // KEEL_SHAREDIMAGE_H
