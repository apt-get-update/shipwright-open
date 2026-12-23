// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see squareimageprovider.h.

#include "squareimageprovider.h"

#include <QImageReader>
#include <QQuickTextureFactory>
#include <QUrl>

KeelSquareImageProvider::KeelSquareImageProvider()
    : QQuickImageProvider(QQmlImageProviderBase::Texture)
{
}

QString KeelSquareImageProvider::localPath(const QString &id)
{
    // Percent-decoded, then a URL that must be a file URL: a bare path has
    // no scheme and gives no image.
    const QUrl url(QUrl::fromPercentEncoding(id.toUtf8()));
    return url.isLocalFile() ? url.toLocalFile() : QString();
}

QImage KeelSquareImageProvider::square(const QString &path, const QSize &requestedSize)
{
    QImageReader reader(path);
    reader.setAutoTransform(true);
    // s from the stored size (before the EXIF turn); the clip rect and the
    // scaled size are in stored coordinates, the turn comes after them (the
    // centred square of a turned picture is the turned centred square).
    const QSize stored = reader.size();
    if (!stored.isValid() || stored.isEmpty())
        return QImage();
    const int full = qMin(stored.width(), stored.height());
    int side = full;
    if (requestedSize.width() > 0)
        side = qMin(side, requestedSize.width());
    if (requestedSize.height() > 0)
        side = qMin(side, requestedSize.height());
    reader.setClipRect(QRect((stored.width() - full) / 2, (stored.height() - full) / 2, full, full));
    reader.setScaledSize(QSize(side, side));
    return reader.read();
}

QQuickTextureFactory *KeelSquareImageProvider::requestTexture(const QString &id, QSize *size,
                                                              const QSize &requestedSize)
{
    const QString path = localPath(id);
    if (path.isEmpty())
        return nullptr;
    const QImage image = square(path, requestedSize);
    if (image.isNull())
        return nullptr;
    if (size)
        *size = image.size();
    return QQuickTextureFactory::textureFactoryForImage(image);
}
