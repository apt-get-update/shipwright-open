// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see overlaygradient.h.

#include "overlaygradient.h"
#include "sharedimage.h"

#include <QFile>
#include <QQmlContext>
#include <QQmlFile>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGImageNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRendererInterface>
#include <QSGTexture>
#include <QtMath>

#include <atomic>
#include <cmath>
#include <cstddef>
#include <cstring>
#include <memory>

KeelOverlayGradient::KeelOverlayGradient(QQuickItem *parent)
    : QQuickItem(parent)
    , m_palette(new KeelPalette(this))
{
    setFlag(ItemHasContents);
    watchOpacity();
}

void KeelOverlayGradient::watchOpacity()
{
    // The software image carries the item's inherited opacity (render()):
    // follow the opacity of the item and of every visual ancestor, and the
    // chain itself when a parent changes.
    for (const QMetaObject::Connection &c : std::as_const(m_opacityConnections))
        disconnect(c);
    m_opacityConnections.clear();
    for (QQuickItem *item = this; item; item = item->parentItem()) {
        m_opacityConnections.append(connect(item, &QQuickItem::opacityChanged, this, [this] {
            if (m_softwareImage)
                update();
        }));
        m_opacityConnections.append(connect(item, &QQuickItem::parentChanged, this, [this] {
            watchOpacity();
            if (m_softwareImage)
                update();
        }));
    }
}

qreal KeelOverlayGradient::inheritedOpacity() const
{
    qreal opacity = 1;
    for (const QQuickItem *item = this; item; item = item->parentItem())
        opacity *= item->opacity();
    return opacity;
}

void KeelOverlayGradient::setNoise(const QUrl &url)
{
    if (m_noise == url)
        return;
    m_noise = url;
    if (isComponentComplete())
        loadNoise();
    emit noiseChanged();
    update();
}

void KeelOverlayGradient::loadNoise()
{
    m_noiseDirty = true;
    m_noiseImage = QImage();
    m_noiseFile.clear();
    if (m_noise.isEmpty())
        return;
    const QQmlContext *context = qmlContext(this);
    const QUrl url = context ? context->resolvedUrl(m_noise) : m_noise;
    const QString file = QQmlFile::urlToLocalFileOrQrc(url);
    // One decoded image per file for every OverlayGradient (sharedimage.h).
    m_noiseImage = keel::shared::image(file, QImage::Format_ARGB32);
    if (m_noiseImage.isNull())
        qWarning("OverlayGradient: cannot load the noise %s", qPrintable(url.toString()));
    else
        m_noiseFile = file;
}

void KeelOverlayGradient::componentComplete()
{
    QQuickItem::componentComplete();
    m_palette->componentComplete();
    loadNoise();  // relative to the now complete context
}

qreal KeelOverlayGradient::devicePixelRatio() const
{
    return window() ? window()->effectiveDevicePixelRatio() : 1.0;
}

KeelOverlayGradient::Corners KeelOverlayGradient::cornerColors() const
{
    // The start edge's two corners get startColor, the others endColor.
    const bool left = m_direction == LeftToRight;
    const bool right = m_direction == RightToLeft;
    const bool top = m_direction == TopToBottom;
    const bool bottom = m_direction == BottomToTop;
    Corners c;
    c.topLeft = (left || top) ? m_startColor : m_endColor;
    c.topRight = (right || top) ? m_startColor : m_endColor;
    c.bottomLeft = (left || bottom) ? m_startColor : m_endColor;
    c.bottomRight = (right || bottom) ? m_startColor : m_endColor;
    return c;
}

namespace {

// The uniform block of overlaygradient.vert/.frag (std140).
struct GradientUniforms {
    float matrix[16];
    float noiseMatrix[16];
    float topLeft[4];
    float topRight[4];
    float bottomLeft[4];
    float bottomRight[4];
    float opacity;
    float noiseWeight;
    float pad[2];
};
static_assert(offsetof(GradientUniforms, opacity) == 192, "std140 layout of overlaygradient.vert");
static_assert(offsetof(GradientUniforms, noiseWeight) == 196, "std140 layout of overlaygradient.frag");

// Straight RGBA, as the spec mixes them.
void putColor(float *out, const QColor &c)
{
    out[0] = c.redF();
    out[1] = c.greenF();
    out[2] = c.blueF();
    out[3] = c.alphaF();
}

// Maps the clip position to the noise's texture coordinates: window pixels
// from the centre of the render target, y down, over the texture's size.
// The texel's v grows downwards on screen on every backend: clip y points up
// on OpenGL (scale -1), down on Vulkan, Metal and Direct3D (scale +1).
QMatrix4x4 noiseMatrixFor(const QSize &noiseSize, const QSize &surface, bool yUpInClip)
{
    QMatrix4x4 m;
    m.scale(1.0f / noiseSize.width(), (yUpInClip ? -1.0f : 1.0f) / noiseSize.height());
    m.scale(surface.width() / 2.0f, surface.height() / 2.0f);
    return m;
}

class GradientMaterial : public QSGMaterial
{
public:
    GradientMaterial() { setFlag(Blending | RequiresFullMatrixExceptTranslate); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const auto *o = static_cast<const GradientMaterial *>(other);
        if (noise != o->noise)
            return noise < o->noise ? -1 : 1;
        if (yUpInClip != o->yUpInClip)
            return yUpInClip ? -1 : 1;
        const auto *a = reinterpret_cast<const float *>(&uniforms);
        const auto *b = reinterpret_cast<const float *>(&o->uniforms);
        for (std::size_t i = 0; i < sizeof(uniforms) / sizeof(float); ++i) {
            if (a[i] != b[i])
                return a[i] < b[i] ? -1 : 1;
        }
        return 0;
    }

    // Everything but qt_Matrix, noiseMatrix and qt_Opacity, which come from
    // the render state.
    GradientUniforms uniforms {};
    QSGTexture *noise = nullptr;
    QSize noiseSize { 1, 1 };
    // Whether the backend's clip space has y pointing up (OpenGL).
    bool yUpInClip = true;
};

class GradientShader : public QSGMaterialShader
{
public:
    GradientShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/overlaygradient.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/overlaygradient.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override
    {
        auto *m = static_cast<GradientMaterial *>(material);
        GradientUniforms u = m->uniforms;
        const QMatrix4x4 matrix = state.combinedMatrix();
        std::memcpy(u.matrix, matrix.constData(), sizeof(u.matrix));
        const QMatrix4x4 nm = noiseMatrixFor(m->noiseSize, state.viewportRect().size(), m->yUpInClip);
        std::memcpy(u.noiseMatrix, nm.constData(), sizeof(u.noiseMatrix));
        u.opacity = state.opacity();
        QByteArray *buf = state.uniformData();
        std::memcpy(buf->data(), &u, qMin<std::size_t>(buf->size(), sizeof(u)));
        return true;
    }
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture,
                            QSGMaterial *material, QSGMaterial *) override
    {
        if (binding != 1)
            return;
        QSGTexture *noise = static_cast<GradientMaterial *>(material)->noise;
        if (noise)
            noise->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
        *texture = noise;
    }
};

QSGMaterialShader *GradientMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new GradientShader;
}

class GradientNode : public QSGGeometryNode
{
public:
    GradientNode()
        : m_geometry(QSGGeometry::defaultAttributes_TexturedPoint2D(), 4)
    {
        setGeometry(&m_geometry);
        setMaterial(&m_material);
    }
    QSGGeometry m_geometry;
    GradientMaterial m_material;
    // The noise, or a black texel (red 0: no dither) when there is none. One
    // texture per window and file for every OverlayGradient (sharedimage.h).
    std::shared_ptr<QSGTexture> m_noise;
};

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources; Sailfish.Silica.private
    // alone (no Silica plugin loaded) draws in software instead, until the
    // Silica plugin loads: only a found file is kept.
    static std::atomic<bool> available { false };
    if (!available.load(std::memory_order_relaxed)
            && QFile::exists(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/overlaygradient.frag.qsb")))
        available.store(true, std::memory_order_relaxed);
    return available.load(std::memory_order_relaxed);
}

// QRhi::isYUpInNDC() by graphics API: true on OpenGL (and the null
// backend), false on Vulkan, Metal and Direct3D.
bool clipYUp(QSGRendererInterface::GraphicsApi api)
{
    switch (api) {
    case QSGRendererInterface::Vulkan:
    case QSGRendererInterface::Metal:
    case QSGRendererInterface::Direct3D11:
#if QT_VERSION >= QT_VERSION_CHECK(6, 6, 0)
    case QSGRendererInterface::Direct3D12:
#endif
        return false;
    default:
        return true;
    }
}

} // namespace

QImage KeelOverlayGradient::render() const
{
    const int w = qCeil(width());
    const int h = qCeil(height());
    if (w <= 0 || h <= 0)
        return {};
    const qreal dpr = devicePixelRatio();
    const QSizeF surface = window() ? QSizeF(window()->size()) * dpr : QSizeF(w, h);
    const Corners c = cornerColors();
    float tl[4], tr[4], bl[4], br[4];
    putColor(tl, c.topLeft);
    putColor(tr, c.topRight);
    putColor(bl, c.bottomLeft);
    putColor(br, c.bottomRight);
    // The spec's opacity o: a = max(0, o·A − n·w), output (rgb·o·a, a). The
    // software renderer multiplies the image by o once more, so the image
    // holds (rgb·a, a / o): on screen (rgb·o·a, a), as the shader draws it.
    const qreal opacity = inheritedOpacity();
    if (opacity <= 0) {
        QImage empty(w, h, QImage::Format_ARGB32_Premultiplied);
        empty.fill(Qt::transparent);
        return empty;
    }
    const bool hasNoise = !m_noiseImage.isNull();
    const int texW = hasNoise ? m_noiseImage.width() : 1;
    const int texH = hasNoise ? m_noiseImage.height() : 1;
    // Item -> window pixels, once for the image (not per pixel).
    const QTransform toFrag = itemTransform(nullptr, nullptr) * QTransform::fromScale(dpr, dpr);
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        const qreal py = y + 0.5;
        const qreal t = py / height();
        for (int x = 0; x < w; ++x) {
            const qreal px = x + 0.5;
            const qreal s = px / width();
            float colour[4];
            for (int i = 0; i < 4; ++i) {
                const qreal topMix = tl[i] + (tr[i] - tl[i]) * s;
                const qreal bottomMix = bl[i] + (br[i] - bl[i]) * s;
                colour[i] = float(topMix + (bottomMix - topMix) * t);
            }
            qreal noise = 0;
            if (hasNoise) {
                const QPointF frag = toFrag.map(QPointF(px, py));
                const int tx = ((qFloor(frag.x() - surface.width() / 2) % texW) + texW) % texW;
                const int ty = ((qFloor(frag.y() - surface.height() / 2) % texH) + texH) % texH;
                noise = qRed(m_noiseImage.pixel(tx, ty)) / 255.0;
            }
            const qreal alpha = qBound<qreal>(0, opacity * colour[3] - noise * m_noiseWeight, 1);
            const qreal stored = qMin<qreal>(1, alpha / opacity);
            line[x] = qRgba(qRound(qMin(qBound<qreal>(0, colour[0], 1) * alpha, stored) * 255),
                            qRound(qMin(qBound<qreal>(0, colour[1], 1) * alpha, stored) * 255),
                            qRound(qMin(qBound<qreal>(0, colour[2], 1) * alpha, stored) * 255),
                            qRound(stored * 255));
        }
    }
    return image;
}

void KeelOverlayGradient::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    // The software image also depends on the window position (the noise).
    if (newGeometry != oldGeometry)
        update();
}

QSGNode *KeelOverlayGradient::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    if (qAbs(width()) <= 1e-12 || qAbs(height()) <= 1e-12) {
        delete old;
        return nullptr;
    }
    const bool software = !shadersAvailable()
            || window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    // The other path's node (the shaders came with the Silica plugin).
    if (old && software != m_softwareImage) {
        delete old;
        old = nullptr;
    }
    m_softwareImage = software;
    if (software) {
        auto *node = static_cast<QSGImageNode *>(old);
        if (!node) {
            node = window()->createImageNode();
            node->setOwnsTexture(true);
        }
        const QImage image = render();
        node->setTexture(window()->createTextureFromImage(image));
        node->setRect(QRectF(QPointF(0, 0), image.size()));
        return node;
    }
    auto *node = static_cast<GradientNode *>(old);
    if (!node)
        node = new GradientNode;
    // The texture coordinate is the corner coordinate (0/1, 0/1).
    QSGGeometry::updateTexturedRectGeometry(&node->m_geometry, QRectF(0, 0, width(), height()),
                                            QRectF(0, 0, 1, 1));
    node->markDirty(QSGNode::DirtyGeometry);

    if (m_noiseDirty || !node->m_noise) {
        QImage image = m_noiseImage;
        QString key = QStringLiteral("noise:") + m_noiseFile;
        if (image.isNull()) {
            image = QImage(1, 1, QImage::Format_ARGB32);
            image.fill(Qt::black);
            key = QStringLiteral("noise:");
        }
        node->m_noise = keel::shared::texture(window(), key, image, [](QSGTexture *t) {
            t->setFiltering(QSGTexture::Nearest);
            t->setHorizontalWrapMode(QSGTexture::Repeat);
            t->setVerticalWrapMode(QSGTexture::Repeat);
        });
        node->m_material.noise = node->m_noise.get();
        node->m_material.noiseSize = image.size();
        m_noiseDirty = false;
    }

    const Corners c = cornerColors();
    GradientUniforms &u = node->m_material.uniforms;
    putColor(u.topLeft, c.topLeft);
    putColor(u.topRight, c.topRight);
    putColor(u.bottomLeft, c.bottomLeft);
    putColor(u.bottomRight, c.bottomRight);
    u.noiseWeight = float(m_noiseWeight);
    node->m_material.yUpInClip = clipYUp(window()->rendererInterface()->graphicsApi());
    node->markDirty(QSGNode::DirtyMaterial);
    return node;
}
