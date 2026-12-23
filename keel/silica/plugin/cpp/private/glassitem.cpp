// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see glassitem.h.

#include "glassitem.h"
#include "keeltheme.h"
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

KeelGlassItem::KeelGlassItem(QQuickItem *parent)
    : QQuickItem(parent)
    , m_palette(new KeelPalette(this))
{
    setFlag(ItemHasContents);
    connect(m_palette, &KeelPalette::parentHighlightedChanged, this, [this] {
        if (!m_highlightedSet)
            emit highlightedChanged();
    });
}

void KeelGlassItem::setHighlighted(bool h)
{
    const bool was = highlighted();
    m_highlightedSet = true;
    m_highlighted = h;
    if (was != h)
        emit highlightedChanged();
}

void KeelGlassItem::resetHighlighted()
{
    const bool was = highlighted();
    m_highlightedSet = false;
    if (was != highlighted())
        emit highlightedChanged();
}

QUrl KeelGlassItem::themePattern()
{
    return QUrl(QStringLiteral("qrc:/qt/qml/Sailfish/Silica/ambience/glass-pattern.png"));
}

void KeelGlassItem::setPattern(const QUrl &url)
{
    m_patternSet = true;
    if (m_pattern == url)
        return;
    m_pattern = url;
    loadPattern();
    emit patternChanged();
    update();
}

void KeelGlassItem::resetPattern()
{
    setPattern(themePattern());
    m_patternSet = false;
}

void KeelGlassItem::loadPattern()
{
    m_patternDirty = true;
    m_patternImage = QImage();
    m_patternFile.clear();
    if (m_pattern.isEmpty())
        return;
    const QQmlContext *context = qmlContext(this);
    const QUrl url = context ? context->resolvedUrl(m_pattern) : m_pattern;
    const QString file = QQmlFile::urlToLocalFileOrQrc(url);
    // One decoded image per file for every GlassItem (sharedimage.h).
    m_patternImage = keel::shared::image(file, QImage::Format_ARGB32_Premultiplied);
    // Keel's theme pattern lives in Sailfish.Silica's resources: without
    // that module the item draws as with no texture, quietly.
    if (m_patternImage.isNull()) {
        if (m_patternSet)
            qWarning("GlassItem: cannot load the pattern %s", qPrintable(url.toString()));
    } else {
        m_patternFile = file;
    }
}

void KeelGlassItem::componentComplete()
{
    QQuickItem::componentComplete();
    m_palette->componentComplete();
    // Theme.itemSizeMedium, truncated to an integer as Silica does.
    const qreal size = std::trunc(keel::themeValue(this, "itemSizeMedium", 100));
    setImplicitSize(size, size);
    loadPattern();  // relative to the now complete context
}

qreal KeelGlassItem::devicePixelRatio() const
{
    return window() ? window()->effectiveDevicePixelRatio() : 1.0;
}

KeelGlassItem::Parameters KeelGlassItem::glassParameters() const
{
    const qreal w = qAbs(width());
    const qreal h = qAbs(height());
    Parameters p {};
    // ratio 0: the core stretches along the long axis, leaving a square's
    // worth of falloff at each end (a capsule); any other ratio: a dot.
    p.centerX = 0.0;
    p.centerY = 0.0;
    if (m_ratio == 0.0) {
        const qreal longSide = qMax(w, h);
        const qreal c = longSide > 0 ? (longSide - qMin(w, h)) / longSide * 0.5 : 0.0;
        (w >= h ? p.centerX : p.centerY) = c;
    }
    p.border = m_radius;
    p.sigma = m_falloffRadius;
    p.brightness = m_brightness * (m_dimmed ? 0.3 : 1.0);
    p.size = 8.0;
    p.dashLength = m_dashed ? m_dashLength : 0.0;
    p.dashPeriod = m_dashLength + m_dashMargin;
    p.dashOffset = m_dashOffset;
    return p;
}

namespace {

// The uniform block of glassitem.vert/.frag (std140).
struct GlassUniforms {
    float matrix[16];
    float patternMatrix[16];
    float color[4];
    float backgroundColor[4];
    float dash[3];
    float opacity;
    float centersize[2];
    float border;
    float sigma;
    float brightness;
    float size;
    float pad[2];
};
static_assert(offsetof(GlassUniforms, opacity) == 172, "std140 layout of glassitem.frag");
static_assert(offsetof(GlassUniforms, size) == 196, "std140 layout of glassitem.frag");

// Colour uniforms are straight RGBA, as Silica sends them.
void putColor(float *out, const QColor &c)
{
    out[0] = c.redF();
    out[1] = c.greenF();
    out[2] = c.blueF();
    out[3] = c.alphaF();
}

// Maps the clip position to the pattern's texture coordinates: window pixels
// from the centre of the render target, y down, over the texture's size.
QMatrix4x4 patternMatrixFor(const QSize &patternSize, const QSize &surface)
{
    QMatrix4x4 m;
    m.scale(1.0f / patternSize.width(), -1.0f / patternSize.height());
    m.scale(surface.width() / 2.0f, surface.height() / 2.0f);
    return m;
}

class GlassMaterial : public QSGMaterial
{
public:
    GlassMaterial() { setFlag(Blending | RequiresFullMatrixExceptTranslate); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const auto *o = static_cast<const GlassMaterial *>(other);
        if (pattern != o->pattern)
            return pattern < o->pattern ? -1 : 1;
        const auto *a = reinterpret_cast<const float *>(&uniforms);
        const auto *b = reinterpret_cast<const float *>(&o->uniforms);
        for (std::size_t i = 0; i < sizeof(uniforms) / sizeof(float); ++i) {
            if (a[i] != b[i])
                return a[i] < b[i] ? -1 : 1;
        }
        return 0;
    }

    // Everything but qt_Matrix and qt_Opacity, which the renderer gives.
    GlassUniforms uniforms {};
    QSGTexture *pattern = nullptr;
    QSize patternSize { 1, 1 };
};

class GlassShader : public QSGMaterialShader
{
public:
    GlassShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/glassitem.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/glassitem.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override
    {
        QByteArray *buf = state.uniformData();
        GlassUniforms u = static_cast<GlassMaterial *>(material)->uniforms;
        const QMatrix4x4 m = state.combinedMatrix();
        std::memcpy(u.matrix, m.constData(), sizeof(u.matrix));
        u.opacity = state.opacity();
        const QMatrix4x4 pm = patternMatrixFor(static_cast<GlassMaterial *>(material)->patternSize,
                                               state.viewportRect().size());
        std::memcpy(u.patternMatrix, pm.constData(), sizeof(u.patternMatrix));
        std::memcpy(buf->data(), &u, qMin<std::size_t>(buf->size(), sizeof(u)));
        return true;
    }
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture,
                            QSGMaterial *material, QSGMaterial *) override
    {
        if (binding != 1)
            return;
        QSGTexture *pattern = static_cast<GlassMaterial *>(material)->pattern;
        if (pattern)
            pattern->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
        *texture = pattern;
    }
};

QSGMaterialShader *GlassMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new GlassShader;
}

class GlassNode : public QSGGeometryNode
{
public:
    GlassNode()
        : m_geometry(QSGGeometry::defaultAttributes_TexturedPoint2D(), 4)
    {
        setGeometry(&m_geometry);
        setMaterial(&m_material);
    }
    QSGGeometry m_geometry;
    GlassMaterial m_material;
    // The pattern, or an opaque texel when there is none: Silica then
    // samples GL texture 0, (0, 0, 0, 1), a pattern term of 1. One texture
    // per window and file for every GlassItem (sharedimage.h).
    std::shared_ptr<QSGTexture> m_pattern;
};

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources; Sailfish.Silica.private
    // alone (no Silica plugin loaded) draws in software instead, until the
    // Silica plugin loads: only a found file is kept.
    static std::atomic<bool> available { false };
    if (!available.load(std::memory_order_relaxed)
            && QFile::exists(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/glassitem.frag.qsb")))
        available.store(true, std::memory_order_relaxed);
    return available.load(std::memory_order_relaxed);
}

qreal smoothstep(qreal e0, qreal e1, qreal x)
{
    const qreal t = qBound<qreal>(0.0, (x - e0) / (e1 - e0), 1.0);
    return t * t * (3 - 2 * t);
}

} // namespace

QImage KeelGlassItem::render() const
{
    const int w = qCeil(width());
    const int h = qCeil(height());
    if (w <= 0 || h <= 0)
        return {};
    const qreal dpr = devicePixelRatio();
    const Parameters p = glassParameters();
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    // As on the GPU: fragments at window pixels; the dashes run along the
    // item's x axis from the window's bottom-left corner (gl_FragCoord), the
    // pattern tiles from the window's centre, y down.
    const QSizeF surface = window() ? QSizeF(window()->size()) * dpr : QSizeF(w, h);
    // Item -> window pixels, once for the image (not per pixel).
    const QTransform toFrag = itemTransform(nullptr, nullptr) * QTransform::fromScale(dpr, dpr);
    const QPointF origin = mapToScene(QPointF(0, 0));
    QPointF axis = mapToScene(QPointF(1, 0)) - origin;
    const qreal axisLength = std::hypot(axis.x(), axis.y());
    axis = axisLength > 0 ? axis / axisLength : QPointF(1, 0);
    float color[4];
    float background[4];
    putColor(color, m_color);
    putColor(background, m_backgroundColor);
    const qreal halfSize = p.size / 2;
    const qreal border = qMax<qreal>(1e-6, p.border);
    const qreal sigma2 = qMax<qreal>(1e-12, p.sigma * p.sigma);
    const bool hasPattern = !m_patternImage.isNull();
    const int texW = hasPattern ? m_patternImage.width() : 1;
    const int texH = hasPattern ? m_patternImage.height() : 1;
    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        const qreal py = y + 0.5;
        for (int x = 0; x < w; ++x) {
            const qreal px = x + 0.5;
            const QPointF frag = toFrag.map(QPointF(px, py));
            // No texture: Silica samples GL texture 0, alpha 1.
            qreal pattern = 1;
            if (hasPattern) {
                const int tx = ((qFloor(frag.x() - surface.width() / 2) % texW) + texW) % texW;
                const int ty = ((qFloor(frag.y() - surface.height() / 2) % texH) + texH) % texH;
                pattern = qAlpha(m_patternImage.pixel(tx, ty)) / 255.0;
            }
            qreal dashOpacity = 1;
            if (p.dashLength > halfSize) {
                const qreal along = frag.x() * axis.x() + (surface.height() - frag.y()) * -axis.y();
                qreal t = std::fmod(along - p.dashOffset, p.dashPeriod);
                if (t < 0)
                    t += p.dashPeriod;
                dashOpacity = smoothstep(0, halfSize, t) * (1 - smoothstep(p.dashLength - halfSize, p.dashLength, t));
            }
            const qreal dx = qMax<qreal>(0, std::abs(px / width() - 0.5) - p.centerX) / (1 - 2 * p.centerX);
            const qreal dy = qMax<qreal>(0, std::abs(py / height() - 0.5) - p.centerY) / (1 - 2 * p.centerY);
            const qreal dd = dx * dx + dy * dy;
            const qreal disc = 1 - smoothstep(0, 1, std::sqrt(dd) / border);
            const qreal shine = dashOpacity * qMin<qreal>(1, std::exp2(-dd / sigma2));
            const qreal haloWeight = shine * (1 - disc);
            const qreal weight = dashOpacity * qMin<qreal>(1, p.brightness * shine * (1 + shine + 2 * disc) * 0.25 + shine * pattern);
            // mix(halo, color, weight) of straight colours, stored as the GPU
            // writes it (the scene graph blends it as premultiplied).
            qreal out[4];
            for (int i = 0; i < 4; ++i)
                out[i] = qBound<qreal>(0, background[i] * haloWeight * (1 - weight) + color[i] * weight, 1);
            line[x] = qRgba(qRound(out[0] * 255), qRound(out[1] * 255), qRound(out[2] * 255), qRound(out[3] * 255));
        }
    }
    return image;
}

void KeelGlassItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        update();
}

QSGNode *KeelGlassItem::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    if (qAbs(width()) <= 1e-12 || qAbs(height()) <= 1e-12) {
        delete old;
        return nullptr;
    }
    const bool software = !shadersAvailable()
            || window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    // The other path's node (the shaders came with the Silica plugin).
    if (old && software != m_softwareNode) {
        delete old;
        old = nullptr;
    }
    m_softwareNode = software;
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
    auto *node = static_cast<GlassNode *>(old);
    if (!node)
        node = new GlassNode;
    const QRectF rect(0, 0, width(), height());
    QSGGeometry::updateTexturedRectGeometry(&node->m_geometry, rect, QRectF(0, 0, 1, 1));
    node->markDirty(QSGNode::DirtyGeometry);

    if (m_patternDirty || !node->m_pattern) {
        QImage image = m_patternImage;
        QString key = QStringLiteral("glass:") + m_patternFile;
        if (image.isNull()) {
            image = QImage(1, 1, QImage::Format_ARGB32_Premultiplied);
            image.fill(Qt::black);
            key = QStringLiteral("glass:");
        }
        node->m_pattern = keel::shared::texture(window(), key, image, [](QSGTexture *t) {
            t->setFiltering(QSGTexture::Linear);
            t->setHorizontalWrapMode(QSGTexture::Repeat);
            t->setVerticalWrapMode(QSGTexture::Repeat);
        });
        node->m_material.pattern = node->m_pattern.get();
        node->m_material.patternSize = image.size();
        m_patternDirty = false;
    }

    const Parameters p = glassParameters();
    GlassUniforms &u = node->m_material.uniforms;
    putColor(u.color, m_color);
    putColor(u.backgroundColor, m_backgroundColor);
    u.dash[0] = float(p.dashLength);
    u.dash[1] = float(p.dashPeriod);
    u.dash[2] = float(p.dashOffset);
    u.centersize[0] = float(p.centerX);
    u.centersize[1] = float(p.centerY);
    u.border = float(p.border);
    u.sigma = float(p.sigma);
    u.brightness = float(p.brightness);
    u.size = float(p.size);
    node->markDirty(QSGNode::DirtyMaterial);
    return node;
}
