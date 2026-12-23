// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// "image://silica-square/<file URL, percent-encoded or not>": the centred
// square of a local picture, as the texture provider of Silica's
// Sailfish.Silica.Background plugin. Clean-room from
// design/silica-spec/6-background-gpu.adoc, section 8 (with its B15
// corrections):
//
// * the id is percent-decoded and must then be a file URL
//   (image://silica-square/file:///path/pic.jpg); anything else, a bare path
//   included, gives no image;
// * s = min(stored width, stored height) (before the EXIF turn), L = s
//   limited by the requested width, then height, when > 0; the centred
//   s x s square is decoded straight to L x L (reader clip rect and scaled
//   size) with the EXIF orientation applied; reported size L x L; a file
//   whose size cannot be read gives no image.
//
// Native also has a fast path on libhybris (gralloc buffer bound as an EGL
// image, BGRA, or RGBA with red and blue swapped when QT_OPENGL_NO_BGRA is
// set): Keel takes the plain path everywhere, a QImage turned into a normal
// Qt texture (the spec's "otherwise" branch).
#ifndef KEEL_SQUAREIMAGEPROVIDER_H
#define KEEL_SQUAREIMAGEPROVIDER_H

#include <QQuickImageProvider>

class KeelSquareImageProvider : public QQuickImageProvider
{
public:
    KeelSquareImageProvider();

    QQuickTextureFactory *requestTexture(const QString &id, QSize *size, const QSize &requestedSize) override;

    // Exposed for tests: the local path of a provider id, empty when the id
    // is not a file URL.
    static QString localPath(const QString &id);
    // The square of `path` (see above); a null image when it cannot be read.
    static QImage square(const QString &path, const QSize &requestedSize);
};

#endif
