// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see glassitem.h.

#include "glassitem.h"
#include "keeltheme.h"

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

void KeelGlassItem::setPattern(const QUrl &url)
{
    if (m_pattern == url)
        return;
    m_pattern = url;
    loadPattern();
    emit patternChanged();
    update();
}

void KeelGlassItem::loadPattern()
{
    m_patternDirty = true;
    m_patternImage = QImage();
    if (m_pattern.isEmpty())
        return;
    const QQmlContext *context = qmlContext(this);
    const QUrl url = context ? context->resolvedUrl(m_pattern) : m_pattern;
    const QString file = QQmlFile::urlToLocalFileOrQrc(url);
    if (file.isEmpty() || !m_patternImage.load(file))
        qWarning("GlassItem: cannot load the pattern %s", qPrintable(url.toString()));
    else
        m_patternImage = m_patternImage.convertToFormat(QImage::Format_ARGB32_Premultiplied);
}

void KeelGlassItem::componentComplete()
{
    QQuickItem::componentComplete();
    m_palette->componentComplete();
    const qreal size = keel::themeValue(this, "itemSizeExtraSmall", 70);
    setImplicitSize(size, size);
    if (!m_pattern.isEmpty())
        loadPattern();  // relative to the now complete context
}

qreal KeelGlassItem::devicePixelRatio() const
{
    return window() ? window()->effectiveDevicePixelRatio() : 1.0;
}

KeelGlassItem::Parameters KeelGlassItem::glassParameters(qreal dpr) const
{
    const qreal w = width();
    const qreal h = height();
    Parameters p {};
    // ratio 1: a dot; ratio 0: the core stretches along the width, leaving a
    // square's worth of falloff at each end (a capsule).
    const qreal capsule = w > h ? 0.5 - h / (2 * w) : 0.0;
    p.centerX = qBound<qreal>(0.0, 1.0 - m_ratio, 1.0) * capsule;
    p.centerY = 0.0;
    p.border = qMax<qreal>(1e-4, m_radius);
    p.sigma = qMax<qreal>(1e-4, M_SQRT2 * m_falloffRadius);
    p.brightness = m_brightness * (m_dimmed ? 0.5 : 1.0);
    p.size = qMax<qreal>(1.0, 2 * m_radius * h * dpr);
    p.dashLength = m_dashed ? qMax<qreal>(0.0, m_dashLength) * dpr : 0.0;
    p.dashPeriod = qMax<qreal>(1.0, (m_dashLength + m_dashMargin) * dpr);
    p.dashOffset = m_dashOffset * dpr;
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

void putPremultiplied(float *out, const QColor &c)
{
    const float a = c.alphaF();
    out[0] = c.redF() * a;
    out[1] = c.greenF() * a;
    out[2] = c.blueF() * a;
    out[3] = a;
}

// Maps item coordinates to the pattern's texture coordinates: the pattern is
// tiled over the scene at device pixels, from the item's scene position.
QMatrix4x4 patternMatrixFor(const QQuickItem *item, const QSize &patternSize, qreal dpr)
{
    QMatrix4x4 m;
    if (patternSize.isEmpty())
        return m;
    const QPointF scene = item->mapToScene(QPointF(0, 0));
    m.scale(dpr / patternSize.width(), dpr / patternSize.height());
    m.translate(scene.x(), scene.y());
    return m;
}

class GlassMaterial : public QSGMaterial
{
public:
    GlassMaterial() { setFlag(Blending | RequiresFullMatrix); }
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
    // The pattern, or a transparent texel when there is none (no pattern term).
    std::unique_ptr<QSGTexture> m_pattern;
};

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources; Sailfish.Silica.private
    // alone (no Silica plugin loaded) draws in software instead.
    static const bool available = QFile::exists(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/glassitem.frag.qsb"));
    return available;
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
    const Parameters p = glassParameters(dpr);
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    // The fragment's position along the item's x axis on the screen, at
    // device pixels (the dashes'), and the pattern's tiling, as on the GPU.
    const QPointF origin = mapToScene(QPointF(0, 0));
    QPointF axis = mapToScene(QPointF(1, 0)) - origin;
    const qreal axisLength = std::hypot(axis.x(), axis.y());
    axis = axisLength > 0 ? axis / axisLength : QPointF(1, 0);
    float color[4];
    float background[4];
    putPremultiplied(color, m_color);
    putPremultiplied(background, m_backgroundColor);
    const qreal halfSize = p.size / 2;
    const qreal sigma2 = p.sigma * p.sigma;
    const bool hasPattern = !m_patternImage.isNull();
    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        const qreal py = y + 0.5;
        for (int x = 0; x < w; ++x) {
            const qreal px = x + 0.5;
            const QPointF frag = mapToScene(QPointF(px, py)) * dpr;
            qreal pattern = 0;
            if (hasPattern) {
                const int tx = ((qFloor(frag.x()) % m_patternImage.width()) + m_patternImage.width()) % m_patternImage.width();
                const int ty = ((qFloor(frag.y()) % m_patternImage.height()) + m_patternImage.height()) % m_patternImage.height();
                pattern = qAlpha(m_patternImage.pixel(tx, ty)) / 255.0;
            }
            qreal dashOpacity = 1;
            if (p.dashLength > halfSize) {
                const qreal along = frag.x() * axis.x() + frag.y() * axis.y();
                qreal t = std::fmod(along - p.dashOffset, p.dashPeriod);
                if (t < 0)
                    t += p.dashPeriod;
                dashOpacity = smoothstep(0, halfSize, t) * (1 - smoothstep(p.dashLength - halfSize, p.dashLength, t));
            }
            const qreal dx = qMax<qreal>(0, std::abs(px / width() - 0.5) - p.centerX) / (1 - 2 * p.centerX);
            const qreal dy = qMax<qreal>(0, std::abs(py / height() - 0.5) - p.centerY) / (1 - 2 * p.centerY);
            const qreal dd = dx * dx + dy * dy;
            const qreal disc = 1 - smoothstep(0, 1, std::sqrt(dd) / p.border);
            const qreal shine = dashOpacity * qMin<qreal>(1, std::exp2(-dd / sigma2));
            const qreal haloWeight = shine * (1 - disc);
            const qreal weight = dashOpacity * qMin<qreal>(1, p.brightness * shine * (1 + shine + 2 * disc) * 0.25 + shine * pattern);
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
    if (width() <= 0 || height() <= 0) {
        delete old;
        return nullptr;
    }
    const bool software = !shadersAvailable()
            || window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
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
        if (image.isNull()) {
            image = QImage(1, 1, QImage::Format_ARGB32_Premultiplied);
            image.fill(Qt::transparent);
        }
        node->m_pattern.reset(window()->createTextureFromImage(image));
        node->m_pattern->setFiltering(QSGTexture::Nearest);
        node->m_pattern->setHorizontalWrapMode(QSGTexture::Repeat);
        node->m_pattern->setVerticalWrapMode(QSGTexture::Repeat);
        node->m_material.pattern = node->m_pattern.get();
        m_patternDirty = false;
    }

    const qreal dpr = devicePixelRatio();
    const Parameters p = glassParameters(dpr);
    GlassUniforms &u = node->m_material.uniforms;
    const QMatrix4x4 pm = patternMatrixFor(this, m_patternImage.size(), dpr);
    std::memcpy(u.patternMatrix, pm.constData(), sizeof(u.patternMatrix));
    putPremultiplied(u.color, m_color);
    putPremultiplied(u.backgroundColor, m_backgroundColor);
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
