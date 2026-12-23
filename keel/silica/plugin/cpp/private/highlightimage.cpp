// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see highlightimage.h.

#include "highlightimage.h"

#include "palette.h"

#include <QtQuick/private/qquickimage_p_p.h>
#include <QtQuick/private/qsgadaptationlayer_p.h>

#include <QFile>
#include <QQuickWindow>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRendererInterface>
#include <QSGTexture>
#include <QSGTextureMaterial>

#include <cmath>
#include <cstddef>
#include <cstring>
#include <memory>

KeelHighlightImage::KeelHighlightImage(QQuickItem *parent)
    : QQuickImage(parent)
{
    // `highlighted` follows the Silica ancestor's until it is set.
    connect(m_style.palette(), &KeelPalette::parentHighlightedChanged, this, [this] {
        if (!m_style.followsParent())
            return;
        // highlighted() just flipped: it was the opposite before.
        const bool wasTinted = !highlighted() || m_colorSet;
        emit highlightedChanged();
        changeTint(wasTinted);
    });
}

void KeelHighlightImage::classBegin()
{
    QQuickImage::classBegin();
    m_style.classBegin();
}

void KeelHighlightImage::componentComplete()
{
    m_style.componentComplete();
    QQuickImage::componentComplete();
}

void KeelHighlightImage::changeTint(bool wasTinted)
{
    update();
    if (wasTinted != isTinted())
        emit tintedChanged();
}

void KeelHighlightImage::setHighlighted(bool highlighted)
{
    const bool wasTinted = isTinted();
    if (m_style.setHighlighted(highlighted)) {
        emit highlightedChanged();
        changeTint(wasTinted);
    }
}

void KeelHighlightImage::resetHighlighted()
{
    const bool wasTinted = isTinted();
    if (m_style.resetHighlighted()) {
        emit highlightedChanged();
        changeTint(wasTinted);
    }
}

void KeelHighlightImage::setColor(const QColor &color)
{
    // Assigning marks the colour set, even when it is the same value. As in
    // Silica an equal value neither repaints nor notifies: the tint shows
    // with the next repaint something else causes.
    const bool wasTinted = isTinted();
    m_colorSet = true;
    if (m_color != color) {
        m_color = color;
        update();
        emit colorChanged();
    }
    if (wasTinted != isTinted())
        emit tintedChanged();
}

void KeelHighlightImage::resetColor()
{
    // As in Silica: already transparent, the reset only clears the mark
    // (no repaint).
    const bool wasTinted = isTinted();
    m_colorSet = false;
    if (m_color != QColor(Qt::transparent)) {
        m_color = Qt::transparent;
        update();
        emit colorChanged();
    }
    if (wasTinted != isTinted())
        emit tintedChanged();
}

void KeelHighlightImage::setHighlightColor(const QColor &color)
{
    if (m_highlightColor == color)
        return;
    m_highlightColor = color;
    update();
    emit highlightColorChanged();
}

void KeelHighlightImage::setColorWeight(qreal weight)
{
    if (m_colorWeight == weight)
        return;
    m_colorWeight = weight;
    update();
    emit colorWeightChanged();
}

void KeelHighlightImage::setMonochromeWeight(qreal weight)
{
    if (m_monochromeWeight == weight)
        return;
    m_monochromeWeight = weight;
    update();
    emit monochromeWeightChanged();
}

QImage KeelHighlightImage::tinted(const QImage &image, const QColor &tint, qreal colorWeight,
                                  qreal monochromeWeight)
{
    QImage out = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    const qreal t[4] = { tint.redF(), tint.greenF(), tint.blueF(), tint.alphaF() };
    for (int y = 0; y < out.height(); ++y) {
        auto *line = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < out.width(); ++x) {
            const QRgb px = line[x];
            const qreal p[4] = { qRed(px) / 255.0, qGreen(px) / 255.0, qBlue(px) / 255.0, qAlpha(px) / 255.0 };
            const qreal a = p[3];
            const qreal aMin = qMax(a, 1.0 / 255.0);
            const qreal m = (std::abs(2 * p[0] - a) + std::abs(2 * p[1] - a) + std::abs(2 * p[2] - a))
                    / aMin / 3;
            const qreal w = colorWeight * (1 - m) + monochromeWeight * m;
            qreal o[4];
            for (int i = 0; i < 4; ++i)
                o[i] = qBound<qreal>(0, (1 - w) * p[i] + w * t[i] * a, 1);
            // A premultiplied pixel keeps its colour within its alpha.
            line[x] = qRgba(qRound(qMin(o[0], o[3]) * 255), qRound(qMin(o[1], o[3]) * 255),
                            qRound(qMin(o[2], o[3]) * 255), qRound(o[3] * 255));
        }
    }
    return out;
}

namespace {

// The uniform block of highlightimage.vert/.frag (std140).
struct TintUniforms {
    float matrix[16];
    float tint[4];
    float opacity;
    float colorWeight;
    float monochromeWeight;
    float pad;
};
static_assert(offsetof(TintUniforms, tint) == 64, "std140 layout of highlightimage.frag");
static_assert(offsetof(TintUniforms, opacity) == 80, "std140 layout of highlightimage.frag");

class TintMaterial : public QSGMaterial
{
public:
    TintMaterial() { setFlag(Blending); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const auto *o = static_cast<const TintMaterial *>(other);
        const qint64 a = texture ? texture->comparisonKey() : 0;
        const qint64 b = o->texture ? o->texture->comparisonKey() : 0;
        if (a != b)
            return a < b ? -1 : 1;
        if (filtering != o->filtering)
            return filtering < o->filtering ? -1 : 1;
        if (mipmapFiltering != o->mipmapFiltering)
            return mipmapFiltering < o->mipmapFiltering ? -1 : 1;
        if (horizontalWrap != o->horizontalWrap)
            return horizontalWrap < o->horizontalWrap ? -1 : 1;
        if (verticalWrap != o->verticalWrap)
            return verticalWrap < o->verticalWrap ? -1 : 1;
        const auto *x = reinterpret_cast<const float *>(&uniforms);
        const auto *y = reinterpret_cast<const float *>(&o->uniforms);
        for (std::size_t i = 0; i < sizeof(uniforms) / sizeof(float); ++i) {
            if (x[i] != y[i])
                return x[i] < y[i] ? -1 : 1;
        }
        return 0;
    }

    // tint and the weights; qt_Matrix and qt_Opacity come from the render state.
    TintUniforms uniforms {};
    // The Image's texture and its sampling, as its own material has them.
    QSGTexture *texture = nullptr;
    QSGTexture::Filtering filtering = QSGTexture::Linear;
    QSGTexture::Filtering mipmapFiltering = QSGTexture::None;
    QSGTexture::WrapMode horizontalWrap = QSGTexture::ClampToEdge;
    QSGTexture::WrapMode verticalWrap = QSGTexture::ClampToEdge;
};

class TintShader : public QSGMaterialShader
{
public:
    TintShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/highlightimage.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/highlightimage.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override
    {
        auto *m = static_cast<TintMaterial *>(material);
        TintUniforms u = m->uniforms;
        const QMatrix4x4 matrix = state.combinedMatrix();
        std::memcpy(u.matrix, matrix.constData(), sizeof(u.matrix));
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
        auto *m = static_cast<TintMaterial *>(material);
        QSGTexture *t = m->texture;
        if (t) {
            t->setFiltering(m->filtering);
            t->setMipmapFiltering(m->mipmapFiltering);
            t->setHorizontalWrapMode(m->horizontalWrap);
            t->setVerticalWrapMode(m->verticalWrap);
            t->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
        }
        *texture = t;
    }
};

QSGMaterialShader *TintMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new TintShader;
}

// The Image's own node as the only child, so that the tint material and the
// tinted image live (and die) with it.
class TintNode : public QSGNode
{
public:
    ~TintNode() override
    {
        // The image node may still point at m_material: it goes first.
        while (QSGNode *child = firstChild()) {
            removeChildNode(child);
            delete child;
        }
    }

    QSGInternalImageNode *image() const { return static_cast<QSGInternalImageNode *>(firstChild()); }

    // Puts the Image's own materials back (before Qt Quick's Image updates
    // its node: it sees its node as it left it).
    void restoreMaterial()
    {
        QSGInternalImageNode *node = image();
        if (node && node->material() == &material) {
            node->setMaterial(baseMaterial);
            node->setOpaqueMaterial(baseOpaqueMaterial);
        }
    }

    TintMaterial material;
    QSGMaterial *baseMaterial = nullptr;
    QSGMaterial *baseOpaqueMaterial = nullptr;
    // The software path: the node draws tintedTexture instead of the Image's.
    std::unique_ptr<QSGTexture> tintedTexture;
    qint64 tintedKey = 0;
    QColor tintedColor;
    qreal tintedColorWeight = -1;
    qreal tintedMonochromeWeight = -1;
    bool textureSwapped = false;
};

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources; Sailfish.Silica.private
    // alone (no Silica plugin loaded) tints in software instead.
    static const bool available = QFile::exists(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/highlightimage.frag.qsb"));
    return available;
}

void putColor(float *out, const QColor &c)
{
    out[0] = c.redF();
    out[1] = c.greenF();
    out[2] = c.blueF();
    out[3] = c.alphaF();
}

} // namespace

QSGNode *KeelHighlightImage::updatePaintNode(QSGNode *old, UpdatePaintNodeData *data)
{
    auto *wrapper = static_cast<TintNode *>(old);
    if (wrapper) {
        wrapper->restoreMaterial();
        // The Image sets its texture on its node only when its pixmap
        // changed: have it put its own back over the tinted one.
        if (wrapper->textureSwapped) {
            static_cast<QQuickImagePrivate *>(QQuickItemPrivate::get(this))->pixmapChanged = true;
            wrapper->textureSwapped = false;
        }
    }
    QSGNode *imageOld = wrapper ? wrapper->firstChild() : nullptr;
    // Qt Quick's Image deletes its old node when there is nothing to draw.
    QSGNode *imageNode = QQuickImage::updatePaintNode(imageOld, data);
    if (!imageNode) {
        delete wrapper;
        return nullptr;
    }
    if (!wrapper)
        wrapper = new TintNode;
    if (wrapper->firstChild() != imageNode) {
        if (QSGNode *stale = wrapper->firstChild()) {
            wrapper->removeChildNode(stale);
            delete stale;
        }
        wrapper->appendChildNode(imageNode);
    }
    if (!isTinted()) {
        wrapper->tintedTexture.reset();
        return wrapper;
    }

    QSGInternalImageNode *node = wrapper->image();
    const QColor tint = tintColor();
    const bool software = !shadersAvailable()
            || window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    // The material takes the plain textured quads, not an antialiased
    // Image's geometry: that one is tinted in software too.
    auto *base = software ? nullptr : dynamic_cast<QSGOpaqueTextureMaterial *>(node->material());
    if (base && node->geometry() && node->geometry()->attributeCount() == 2 && base->texture()) {
        TintMaterial &m = wrapper->material;
        m.texture = base->texture();
        m.filtering = base->filtering();
        m.mipmapFiltering = base->mipmapFiltering();
        m.horizontalWrap = base->horizontalWrapMode();
        m.verticalWrap = base->verticalWrapMode();
        putColor(m.uniforms.tint, tint);
        m.uniforms.colorWeight = float(m_colorWeight);
        m.uniforms.monochromeWeight = float(m_monochromeWeight);
        wrapper->baseMaterial = node->material();
        wrapper->baseOpaqueMaterial = node->opaqueMaterial();
        node->setMaterial(&m);
        node->setOpaqueMaterial(nullptr);
        node->markDirty(QSGNode::DirtyMaterial);
        wrapper->tintedTexture.reset();
        return wrapper;
    }

    const QImage source = image();
    if (source.isNull())
        return wrapper;  // a texture without an image (compressed): untinted
    if (!wrapper->tintedTexture || wrapper->tintedKey != source.cacheKey() || wrapper->tintedColor != tint
        || wrapper->tintedColorWeight != m_colorWeight || wrapper->tintedMonochromeWeight != m_monochromeWeight) {
        wrapper->tintedTexture.reset(window()->createTextureFromImage(
                tinted(source, tint, m_colorWeight, m_monochromeWeight)));
        wrapper->tintedKey = source.cacheKey();
        wrapper->tintedColor = tint;
        wrapper->tintedColorWeight = m_colorWeight;
        wrapper->tintedMonochromeWeight = m_monochromeWeight;
    }
    node->setTexture(wrapper->tintedTexture.get());
    node->update();
    wrapper->textureSwapped = true;
    return wrapper;
}
