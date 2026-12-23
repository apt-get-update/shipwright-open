// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see roundedwindowcorners.h.

#include "roundedwindowcorners.h"

#include <QFile>
#include <QPainter>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRenderNode>
#include <QSGRendererInterface>
#include <QtMath>

#include <cstring>

KeelRoundedWindowCorners::KeelRoundedWindowCorners(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

void KeelRoundedWindowCorners::setRadius(qreal radius)
{
    if (m_radius == radius)
        return;
    m_radius = radius;
    update();  // before the signal, as Silica
    emit radiusChanged();
}

void KeelRoundedWindowCorners::setCorners(Corners corners)
{
    if (m_corners == corners)
        return;
    m_corners = corners;
    update();  // before the signal, as Silica
    emit cornersChanged();
}

qreal KeelRoundedWindowCorners::coverage(qreal radius, qreal squaredOffset)
{
    // smoothstep from (radius - 0.5)^2 (still inside: 0) to (radius + 0.5)^2
    // (outside: 1). The spec writes the edges as "(radius + 0.5)^2 ->
    // (radius - 0.5)^2" with "0 inside the arc, 1 outside": this is the order
    // that gives that result.
    const qreal inner = qMax<qreal>(0, radius - 0.5);
    const qreal e0 = inner * inner;
    const qreal e1 = (radius + 0.5) * (radius + 0.5);
    const qreal t = qBound<qreal>(0, (squaredOffset - e0) / (e1 - e0), 1);
    return t * t * (3 - 2 * t);
}

QImage KeelRoundedWindowCorners::coverageImage(qreal radius, qreal dpr)
{
    const qreal r = radius * dpr;
    const int side = qCeil(r);
    if (side <= 0)
        return {};
    QImage image(side, side, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < side; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < side; ++x) {
            // Pixel centres, as the GPU samples them.
            const qreal dx = x + 0.5 - r;
            const qreal dy = y + 0.5 - r;
            const int a = qRound(coverage(r, dx * dx + dy * dy) * 255);
            line[x] = qRgba(0, 0, 0, a);
        }
    }
    image.setDevicePixelRatio(dpr);
    return image;
}

bool KeelRoundedWindowCorners::drawsNothing() const
{
    return m_corners == None || m_radius <= 0 || width() <= 0 || height() <= 0;
}

qreal KeelRoundedWindowCorners::devicePixelRatio() const
{
    return window() ? window()->effectiveDevicePixelRatio() : 1.0;
}

void KeelRoundedWindowCorners::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        update();
}

void KeelRoundedWindowCorners::itemChange(ItemChange change, const ItemChangeData &data)
{
    QQuickItem::itemChange(change, data);
    if (change == ItemSceneChange) {
        // One connection, to the current window only: re-parenting used to
        // add one more each time.
        disconnect(m_invalidatedConnection);
        m_invalidatedConnection = {};
        if (data.window) {
            m_invalidatedConnection = connect(data.window, &QQuickWindow::sceneGraphInvalidated, this,
                                              &KeelRoundedWindowCorners::invalidateSceneGraph, Qt::DirectConnection);
        }
    }
}

void KeelRoundedWindowCorners::invalidateSceneGraph()
{
    // The scene graph deletes its nodes itself; only start afresh.
    m_resetNode = true;
}

namespace {

// The uniform block of roundedwindowcorners.vert/.frag (std140).
struct CornerUniforms {
    float matrix[16];
    float radius;  // device pixels
    float scale;   // device pixels per item unit
    float pad[2];
};

// position (item units), corner coordinate (item units from the arc centre)
struct CornerVertex {
    float x, y;
    float cx, cy;
};

const QSGGeometry::AttributeSet &cornerAttributes()
{
    static const QSGGeometry::Attribute attributes[] = {
        QSGGeometry::Attribute::createWithAttributeType(0, 2, QSGGeometry::FloatType,
                                                        QSGGeometry::PositionAttribute),
        QSGGeometry::Attribute::createWithAttributeType(1, 2, QSGGeometry::FloatType,
                                                        QSGGeometry::TexCoordAttribute),
    };
    static const QSGGeometry::AttributeSet set = { 2, sizeof(CornerVertex), attributes };
    return set;
}

class CornerMaterial : public QSGMaterial
{
public:
    CornerMaterial() { setFlag(Blending | RequiresFullMatrix); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const auto *o = static_cast<const CornerMaterial *>(other);
        if (radius != o->radius)
            return radius < o->radius ? -1 : 1;
        if (scale != o->scale)
            return scale < o->scale ? -1 : 1;
        return 0;
    }
    float radius = 0;
    float scale = 1;
};

class CornerShader : public QSGMaterialShader
{
public:
    CornerShader()
    {
        setFlag(UpdatesGraphicsPipelineState);
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/roundedwindowcorners.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/roundedwindowcorners.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override
    {
        const auto *m = static_cast<CornerMaterial *>(material);
        CornerUniforms u {};
        const QMatrix4x4 matrix = state.combinedMatrix();
        std::memcpy(u.matrix, matrix.constData(), sizeof(u.matrix));
        u.radius = m->radius;
        u.scale = m->scale;
        QByteArray *buf = state.uniformData();
        std::memcpy(buf->data(), &u, qMin<std::size_t>(buf->size(), sizeof(u)));
        return true;
    }
    // destination x (1 - source alpha), colour and alpha alike.
    bool updateGraphicsPipelineState(RenderState &, GraphicsPipelineState *ps, QSGMaterial *,
                                     QSGMaterial *) override
    {
        ps->blendEnable = true;
        ps->srcColor = GraphicsPipelineState::Zero;
        ps->dstColor = GraphicsPipelineState::OneMinusSrcAlpha;
        return true;
    }
};

QSGMaterialShader *CornerMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new CornerShader;
}

class CornerNode : public QSGGeometryNode
{
public:
    CornerNode()
        : m_geometry(cornerAttributes(), 0)
    {
        m_geometry.setDrawingMode(QSGGeometry::DrawTriangles);
        setGeometry(&m_geometry);
        setMaterial(&m_material);
    }
    QSGGeometry m_geometry;
    CornerMaterial m_material;
};

// The software scene graph: the coverage image of each corner painted with
// CompositionMode_DestinationOut, which is the same blend.
class SoftwareCornerNode : public QSGRenderNode
{
public:
    explicit SoftwareCornerNode(QQuickWindow *window)
        : m_window(window)
    {
    }
    void render(const RenderState *state) override
    {
        auto *painter = static_cast<QPainter *>(
                m_window->rendererInterface()->getResource(m_window, QSGRendererInterface::PainterResource));
        if (!painter || image.isNull())
            return;
        painter->save();
        // The clip region is in the painter's entry coordinates: set it
        // before the item's transform, or an item away from the window's
        // origin clips its own corners away.
        const QRegion *clip = state->clipRegion();
        if (clip && !clip->isEmpty())
            painter->setClipRegion(*clip, Qt::ReplaceClip);
        painter->setTransform(matrix()->toTransform());
        painter->setCompositionMode(QPainter::CompositionMode_DestinationOut);
        const QSizeF side = image.deviceIndependentSize();
        const QTransform base = painter->transform();
        const struct {
            KeelRoundedWindowCorners::Corner corner;
            qreal x, y, sx, sy;
        } placements[] = {
            { KeelRoundedWindowCorners::TopLeft, 0, 0, 1, 1 },
            { KeelRoundedWindowCorners::TopRight, size.width(), 0, -1, 1 },
            { KeelRoundedWindowCorners::BottomRight, size.width(), size.height(), -1, -1 },
            { KeelRoundedWindowCorners::BottomLeft, 0, size.height(), 1, -1 },
        };
        for (const auto &p : placements) {
            if (!(corners & p.corner))
                continue;
            QTransform t = base;
            t.translate(p.x, p.y);
            t.scale(p.sx, p.sy);
            painter->setTransform(t);
            painter->drawImage(QRectF(QPointF(0, 0), side), image);
        }
        painter->restore();
    }
    RenderingFlags flags() const override { return BoundedRectRendering; }
    QRectF rect() const override { return QRectF(QPointF(0, 0), size); }

    QQuickWindow *m_window;
    QImage image;
    QSizeF size;
    KeelRoundedWindowCorners::Corners corners;
    qreal imageRadius = -1;
    qreal imageDpr = -1;
};

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources (as GlassItem's).
    static const bool available = QFile::exists(
            QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/roundedwindowcorners.frag.qsb"));
    return available;
}

} // namespace

QSGNode *KeelRoundedWindowCorners::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    if (m_resetNode) {
        delete old;
        old = nullptr;
        m_resetNode = false;
    }
    if (drawsNothing()) {
        delete old;
        return nullptr;
    }
    const qreal w = width();
    const qreal h = height();
    // Patches never overlap: a radius beyond half the short side is cut.
    const qreal r = qMin(m_radius, qMin(w, h) / 2);
    const qreal dpr = devicePixelRatio();

    if (window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software) {
        auto *node = old && old->type() == QSGNode::RenderNodeType ? static_cast<SoftwareCornerNode *>(old)
                                                                   : nullptr;
        if (!node) {
            delete old;
            node = new SoftwareCornerNode(window());
        }
        if (node->imageRadius != r || node->imageDpr != dpr) {
            node->image = coverageImage(r, dpr);
            node->imageRadius = r;
            node->imageDpr = dpr;
        }
        node->size = QSizeF(w, h);
        node->corners = m_corners;
        node->markDirty(QSGNode::DirtyMaterial);
        return node;
    }
    if (!shadersAvailable()) {
        delete old;
        return nullptr;
    }

    auto *node = old && old->type() == QSGNode::GeometryNodeType ? static_cast<CornerNode *>(old) : nullptr;
    if (!node) {
        delete old;
        node = new CornerNode;
    }
    // One radius x radius square per selected corner, its corner coordinate
    // running from the arc centre (radius, radius in from the corner).
    const struct {
        Corner corner;
        qreal x0, y0, x1, y1;  // the patch
        qreal cx, cy;          // the arc centre
    } patches[] = {
        { TopLeft, 0, 0, r, r, r, r },
        { TopRight, w - r, 0, w, r, w - r, r },
        { BottomRight, w - r, h - r, w, h, w - r, h - r },
        { BottomLeft, 0, h - r, r, h, r, h - r },
    };
    int count = 0;
    for (const auto &p : patches)
        count += (m_corners & p.corner) ? 6 : 0;
    node->m_geometry.allocate(count);
    auto *v = static_cast<CornerVertex *>(node->m_geometry.vertexData());
    for (const auto &p : patches) {
        if (!(m_corners & p.corner))
            continue;
        const QPointF quad[6] = { { p.x0, p.y0 }, { p.x1, p.y0 }, { p.x0, p.y1 },
                                  { p.x1, p.y0 }, { p.x1, p.y1 }, { p.x0, p.y1 } };
        for (const QPointF &q : quad) {
            *v++ = { float(q.x()), float(q.y()), float(q.x() - p.cx), float(q.y() - p.cy) };
        }
    }
    node->m_material.radius = float(r * dpr);
    node->m_material.scale = float(dpr);
    node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);
    return node;
}
