// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see background.h.

#include "background.h"
#include "sharedimage.h"

#include <QCryptographicHash>
#include <QFile>
#include <QHash>
#include <QJSValue>
#include <QMatrix4x4>
#include <QQmlContext>
#include <QQmlFile>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGImageNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRendererInterface>
#include <QSGTexture>
#include <QSGTextureProvider>
#include <QtMath>

#include <array>
#include <atomic>
#include <cmath>
#include <cstring>
#include <memory>
#include <vector>

namespace keel::background {

enum class Kind {
    PositionMatrix,   // item -> clip (the scene graph's combined matrix)
    PatternMatrix,    // clip -> pattern texture coordinates
    TransformMatrix,  // clip -> the transformMatrix frame
    Edge,             // silica_edge
    Opacity,          // silica_opacity
    Float,            // user: real
    Color,            // user: color, premultiplied
    Matrix,           // user: matrix4x4
};

enum class Source {
    Pattern,  // patternTexture: patternItem's texture
    Url,      // a user url property
};

struct Uniform {
    const char *name;
    Kind kind;
    int offset;
};

struct Sampler {
    const char *name;
    int binding;
    Source source;
};

enum class Id { Glass, Color };

struct Program {
    Id id;
    const char *name;
    // SHA-1 of the whitespace-simplified vertex and fragment texts.
    const char *vertexSha1;
    const char *fragmentSha1;
    const char *vertexQsb;
    const char *fragmentQsb;
    int uniformSize;
    std::vector<Uniform> uniforms;
    std::vector<Sampler> samplers;
    mutable QSGMaterialType type;
};

namespace {

// The glass material of Silica's BSD Background/CommonKeyboardMaterials.qml
// (its two shader strings); qml/shaders/background-glass.*.
const Program glassProgram {
    Id::Glass, "glass",
    "856ebefd8787be327c19bad66be955c511643bc3",
    "7114411e6506b265465f4f0d6fe2e715cf6f73e0",
    ":/qt/qml/Sailfish/Silica/shaders/background-glass.vert.qsb",
    ":/qt/qml/Sailfish/Silica/shaders/background-glass.frag.qsb",
    304,
    {
        { "positionMatrix", Kind::PositionMatrix, 0 },
        { "patternMatrix", Kind::PatternMatrix, 64 },
        { "transformMatrix", Kind::TransformMatrix, 128 },
        { "noiseMatrix", Kind::Matrix, 192 },
        { "color", Kind::Color, 256 },
        { "highlightBackgroundColor", Kind::Color, 272 },
        { "silica_edge", Kind::Edge, 288 },
        { "silica_opacity", Kind::Opacity, 296 },
    },
    {
        { "patternTexture", 1, Source::Pattern },
        { "noiseTexture", 2, Source::Url },
    },
    {},
};

// Keel's colour material, whose whitespace-simplified texts are
//   attribute highp vec4 position; uniform highp mat4 positionMatrix;
//   void backgroundMain() { gl_Position = positionMatrix * position; }
// and
//   uniform lowp vec4 color; void backgroundMain() { gl_FragColor = color; }
// qml/shaders/background-color.*.
const Program colorProgram {
    Id::Color, "color",
    "a2b8bc6c5bb570e35d6bed1769b885a4bfdbba8a",
    "0b07077524b065ed1b6873b1376cd357964b5aee",
    ":/qt/qml/Sailfish/Silica/shaders/background-color.vert.qsb",
    ":/qt/qml/Sailfish/Silica/shaders/background-color.frag.qsb",
    96,
    {
        { "positionMatrix", Kind::PositionMatrix, 0 },
        { "color", Kind::Color, 64 },
        { "silica_edge", Kind::Edge, 80 },
        { "silica_opacity", Kind::Opacity, 88 },
    },
    {},
    {},
};

const Program *const programs[] = { &glassProgram, &colorProgram };

QByteArray sha1(const QString &source)
{
    return QCryptographicHash::hash(source.simplified().toUtf8(), QCryptographicHash::Sha1).toHex();
}

const Program *findProgram(const QString &vertex, const QString &fragment)
{
    if (vertex.isEmpty() || fragment.isEmpty())
        return nullptr;
    const QByteArray v = sha1(vertex);
    const QByteArray f = sha1(fragment);
    for (const Program *p : programs) {
        if (v == p->vertexSha1 && f == p->fragmentSha1)
            return p;
    }
    return nullptr;
}

bool shadersAvailable()
{
    // The shaders are in Sailfish.Silica's resources (as GlassItem's); only
    // a found file is kept, so the GPU path starts once that plugin loads.
    static std::atomic<bool> available { false };
    if (!available.load(std::memory_order_relaxed) && QFile::exists(QString::fromLatin1(glassProgram.fragmentQsb)))
        available.store(true, std::memory_order_relaxed);
    return available.load(std::memory_order_relaxed);
}

struct Rgba {
    float r = 0, g = 0, b = 0, a = 0;
    Rgba operator*(float k) const { return { r * k, g * k, b * k, a * k }; }
    Rgba operator+(const Rgba &o) const { return { r + o.r, g + o.g, b + o.b, a + o.a }; }
};

Rgba premultiplied(const QColor &c)
{
    const float a = float(c.alphaF());
    return { float(c.redF()) * a, float(c.greenF()) * a, float(c.blueF()) * a, a };
}

Rgba texel(const QImage &image, int x, int y)
{
    const int w = image.width();
    const int h = image.height();
    const QRgb p = image.pixel(((x % w) + w) % w, ((y % h) + h) % h);
    return { qRed(p) / 255.f, qGreen(p) / 255.f, qBlue(p) / 255.f, qAlpha(p) / 255.f };
}

// Linear filtering, repeat wrap (the samplers' state); premultiplied image.
// No texture: a GLES unbound unit reads opaque black.
Rgba sample(const QImage &image, qreal u, qreal v)
{
    if (image.isNull())
        return { 0, 0, 0, 1 };
    const qreal x = u * image.width() - 0.5;
    const qreal y = v * image.height() - 0.5;
    const int x0 = qFloor(x);
    const int y0 = qFloor(y);
    const float fx = float(x - x0);
    const float fy = float(y - y0);
    const Rgba top = texel(image, x0, y0) * (1 - fx) + texel(image, x0 + 1, y0) * fx;
    const Rgba bottom = texel(image, x0, y0 + 1) * (1 - fx) + texel(image, x0 + 1, y0 + 1) * fx;
    return top * (1 - fy) + bottom * fy;
}

QColor toColor(const QVariant &value)
{
    return value.canConvert<QColor>() ? value.value<QColor>() : QColor();
}

QMatrix4x4 toMatrix(const QVariant &value)
{
    QVariant v = value;
    if (v.metaType() == QMetaType::fromType<QJSValue>())
        v = v.value<QJSValue>().toVariant();
    if (v.canConvert<QMatrix4x4>())
        return v.value<QMatrix4x4>();
    return QMatrix4x4();
}

float toFloat(const QVariant &value)
{
    return value.isValid() ? value.toFloat() : 0.f;
}

// The rounded edge: 1 - smoothstep(lo, hi, d^2).
struct Edge {
    float lo = 1, hi = 2;  // the fill's: coverage 1 at a corner offset of 0
};

Edge cornerEdge(qreal radius)
{
    return { float((radius - 0.5) * (radius - 0.5)), float((radius + 0.5) * (radius + 0.5)) };
}

float coverage(const Edge &e, float d2)
{
    const float t = qBound(0.f, (d2 - e.lo) / (e.hi - e.lo), 1.f);
    return 1.f - t * t * (3.f - 2.f * t);
}

struct Vertex {
    float x, y;    // position (item coordinates)
    float cx, cy;  // silica_corner
};

const QSGGeometry::AttributeSet &vertexAttributes()
{
    static const QSGGeometry::Attribute attributes[] = {
        QSGGeometry::Attribute::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
        QSGGeometry::Attribute::createWithAttributeType(1, 2, QSGGeometry::FloatType, QSGGeometry::TexCoordAttribute),
    };
    static const QSGGeometry::AttributeSet set = { 2, int(sizeof(Vertex)), attributes };
    return set;
}

// A corner triangle: the corner point and the two points r along its edges.
struct CornerTriangle {
    QPointF corner;
    int xSign, ySign;  // towards the item's inside
    qreal rc;          // r for a rounded corner, 0 for a square one
};

std::array<CornerTriangle, 4> cornerTriangles(int corners, qreal w, qreal h, qreal r)
{
    auto rc = [&](int flag) { return (corners & flag) ? r : 0.0; };
    return { {
        { QPointF(0, 0), 1, 1, rc(KeelBackground::TopLeft) },
        { QPointF(w, 0), -1, 1, rc(KeelBackground::TopRight) },
        { QPointF(w, h), -1, -1, rc(KeelBackground::BottomRight) },
        { QPointF(0, h), 1, -1, rc(KeelBackground::BottomLeft) },
    } };
}

// The fill, a triangle strip: the octagon (spec order), or the rectangle.
std::vector<Vertex> fillVertices(qreal w, qreal h, qreal r)
{
    auto v = [](qreal x, qreal y) { return Vertex { float(x), float(y), 0.f, 0.f }; };
    if (r <= 0)
        return { v(0, 0), v(w, 0), v(0, h), v(w, h) };
    return { v(w - r, 0), v(r, 0), v(w, r), v(0, r), v(w, h - r), v(0, h - r), v(w - r, h), v(r, h) };
}

std::vector<Vertex> cornerVertices(int corners, qreal w, qreal h, qreal r)
{
    std::vector<Vertex> out;
    if (r <= 0)
        return out;
    for (const CornerTriangle &t : cornerTriangles(corners, w, h, r)) {
        const float rc = float(t.rc);
        const QPointF p = t.corner;
        out.push_back({ float(p.x()), float(p.y()), rc, rc });
        out.push_back({ float(p.x() + t.xSign * r), float(p.y()), 0.f, rc });
        out.push_back({ float(p.x()), float(p.y() + t.ySign * r), rc, 0.f });
    }
    return out;
}

// A map of item coordinates given by where it sends (0, 0), (1, 0), (0, 1).
template<typename F>
QTransform affine(F map)
{
    const QPointF o = map(QPointF(0, 0));
    const QPointF x = map(QPointF(1, 0)) - o;
    const QPointF y = map(QPointF(0, 1)) - o;
    return QTransform(x.x(), x.y(), y.x(), y.y(), o.x(), o.y());
}

QImage loadImage(const QUrl &url)
{
    // Decoded once per file for every item (sharedimage.h).
    return keel::shared::image(QQmlFile::urlToLocalFileOrQrc(url), QImage::Format_ARGB32_Premultiplied);
}

// --- RHI ------------------------------------------------------------------

// One of native's three node materials: plain (the fill's opaque material:
// silica_opacity 1), opacity (the fill) or rounded (the corner node); all
// run the program's one QSB pair.
class BackgroundMaterial : public QSGMaterial
{
public:
    BackgroundMaterial(const Program *p, bool plain)
        : program(p)
        , plain(plain)
        , uniforms(p->uniformSize, '\0')
    {
        setFlag(RequiresFullMatrix);
    }
    QSGMaterialType *type() const override { return &program->type; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const auto *o = static_cast<const BackgroundMaterial *>(other);
        if (program != o->program)
            return program < o->program ? -1 : 1;
        if (plain != o->plain)
            return plain ? -1 : 1;
        for (std::size_t i = 0; i < textures.size(); ++i) {
            if (textures[i] != o->textures[i])
                return textures[i] < o->textures[i] ? -1 : 1;
        }
        if (const int c = std::memcmp(uniforms.constData(), o->uniforms.constData(), uniforms.size()))
            return c < 0 ? -1 : 1;
        if (patternFromItem != o->patternFromItem || transformFromItem != o->transformFromItem)
            return this < o ? -1 : 1;
        return 0;
    }

    const Program *program;
    bool plain;
    // The user uniforms and silica_edge, as the shader's block has them;
    // the matrices and the opacity are written per frame.
    QByteArray uniforms;
    QMatrix4x4 patternFromItem;    // item -> pattern coordinates
    QMatrix4x4 transformFromItem;  // item -> the transformMatrix frame
    std::array<QSGTexture *, 4> textures {};  // by binding
};

class BackgroundShader : public QSGMaterialShader
{
public:
    explicit BackgroundShader(const Program *p)
        : m_program(p)
    {
        setShaderFileName(VertexStage, QString::fromLatin1(p->vertexQsb));
        setShaderFileName(FragmentStage, QString::fromLatin1(p->fragmentQsb));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *newMaterial, QSGMaterial *) override
    {
        auto *m = static_cast<BackgroundMaterial *>(newMaterial);
        // Straight into the renderer's block: the material's uniforms, then
        // the matrices and the opacity over them (no copy of the block).
        QByteArray *buf = state.uniformData();
        const qsizetype size = qMin<qsizetype>(buf->size(), m->uniforms.size());
        char *out = buf->data();
        std::memcpy(out, m->uniforms.constData(), size);
        const QMatrix4x4 position = state.combinedMatrix();
        // The inverse only when the item -> clip matrix changed.
        if (!m_hasFromClip || position != m_position) {
            m_position = position;
            m_fromClip = position.inverted();
            m_hasFromClip = true;
        }
        auto put = [&](const Uniform &uniform, const void *data, qsizetype bytes) {
            if (uniform.offset + bytes <= size)
                std::memcpy(out + uniform.offset, data, bytes);
        };
        for (const Uniform &uniform : m_program->uniforms) {
            switch (uniform.kind) {
            case Kind::PositionMatrix:
                put(uniform, position.constData(), 64);
                break;
            case Kind::PatternMatrix: {
                const QMatrix4x4 pm = m->patternFromItem * m_fromClip;
                put(uniform, pm.constData(), 64);
                break;
            }
            case Kind::TransformMatrix: {
                const QMatrix4x4 tm = m->transformFromItem * m_fromClip;
                put(uniform, tm.constData(), 64);
                break;
            }
            case Kind::Opacity: {
                const float opacity = m->plain ? 1.f : state.opacity();
                put(uniform, &opacity, sizeof(float));
                break;
            }
            default:
                break;
            }
        }
        return true;
    }
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture, QSGMaterial *newMaterial,
                            QSGMaterial *) override
    {
        auto *m = static_cast<BackgroundMaterial *>(newMaterial);
        if (binding < 0 || binding >= int(m->textures.size()))
            return;
        QSGTexture *t = m->textures[binding];
        if (!t)
            return;
        // Out of the atlas, linear, repeat, no mipmaps (spec P3 Q6).
        if (t->isAtlasTexture())
            t = t->removedFromAtlas(state.resourceUpdateBatch());
        t->setFiltering(QSGTexture::Linear);
        t->setMipmapFiltering(QSGTexture::None);
        t->setHorizontalWrapMode(QSGTexture::Repeat);
        t->setVerticalWrapMode(QSGTexture::Repeat);
        t->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
        *texture = t;
    }

private:
    const Program *m_program;
    // The last item -> clip matrix and its inverse.
    QMatrix4x4 m_position;
    QMatrix4x4 m_fromClip;
    bool m_hasFromClip = false;
};

QSGMaterialShader *BackgroundMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new BackgroundShader(program);
}

class BackgroundNode : public QSGNode
{
public:
    BackgroundNode(const Program *p, int version, const KeelBackgroundMaterial *owner)
        : program(p)
        , version(version)
        , owner(owner)
    {
        fill = makePart(QSGGeometry::DrawTriangleStrip, new BackgroundMaterial(p, false));
        fill->setOpaqueMaterial(new BackgroundMaterial(p, true));
        fill->setFlag(QSGNode::OwnsOpaqueMaterial);
        corners = makePart(QSGGeometry::DrawTriangles, new BackgroundMaterial(p, false));
    }
    std::array<BackgroundMaterial *, 3> materials() const
    {
        return { static_cast<BackgroundMaterial *>(fill->opaqueMaterial()),
                 static_cast<BackgroundMaterial *>(fill->material()),
                 static_cast<BackgroundMaterial *>(corners->material()) };
    }

    const Program *program;
    int version;
    const KeelBackgroundMaterial *owner;
    QSGGeometryNode *fill = nullptr;
    QSGGeometryNode *corners = nullptr;
    std::unique_ptr<QSGTexture> black;    // a sampler without a texture
    std::unique_ptr<QSGTexture> pattern;  // the pattern when its item gives no texture
    QUrl patternUrl;
    QHash<QUrl, std::shared_ptr<QSGTexture>> urlTextures;
    // What the vertices were made for: new ones only when it changes.
    qreal geometryWidth = -1;
    qreal geometryHeight = -1;
    qreal geometryRadius = -1;
    int geometryCorners = -1;

private:
    QSGGeometryNode *makePart(QSGGeometry::DrawingMode mode, QSGMaterial *material)
    {
        auto *node = new QSGGeometryNode;
        auto *geometry = new QSGGeometry(vertexAttributes(), 0);
        geometry->setDrawingMode(mode);
        node->setGeometry(geometry);
        node->setFlag(QSGNode::OwnsGeometry);
        node->setMaterial(material);
        node->setFlag(QSGNode::OwnsMaterial);
        appendChildNode(node);
        return node;
    }
};

void putFloats(QByteArray &block, int offset, const float *values, int count)
{
    std::memcpy(block.data() + offset, values, count * sizeof(float));
}

} // namespace
} // namespace keel::background

using namespace keel::background;

// --- Material ---------------------------------------------------------------

KeelBackgroundMaterial::KeelBackgroundMaterial(QObject *parent)
    : QObject(parent)
{
    connect(this, &KeelBackgroundMaterial::vertexShaderChanged, this, &KeelBackgroundMaterial::updateAttributes);
    connect(this, &KeelBackgroundMaterial::fragmentShaderChanged, this, &KeelBackgroundMaterial::updateAttributes);
}

void KeelBackgroundMaterial::setVertexShader(const QString &source)
{
    if (m_vertexShader == source)
        return;
    m_vertexShader = source;
    emit vertexShaderChanged();
}

void KeelBackgroundMaterial::setFragmentShader(const QString &source)
{
    if (m_fragmentShader == source)
        return;
    m_fragmentShader = source;
    emit fragmentShaderChanged();
}

void KeelBackgroundMaterial::setPatternSize(const QSizeF &size)
{
    if (m_patternSize == size)
        return;
    m_patternSize = size;
    emit patternSizeChanged();
    emit materialChanged();
}

void KeelBackgroundMaterial::setBlending(bool blending)
{
    if (m_blending == blending)
        return;
    m_blending = blending;
    emit blendingChanged();
    emit materialChanged();
}

void KeelBackgroundMaterial::setVisible(bool visible)
{
    if (m_visible == visible)
        return;
    m_visible = visible;
    emit visibleChanged();
    emit materialChanged();
}

void KeelBackgroundMaterial::updateAttributes()
{
    ++m_version;
    m_program = findProgram(m_vertexShader, m_fragmentShader);
    emit materialChanged();
}

void KeelBackgroundMaterial::componentComplete()
{
    m_complete = true;
    // The material's own QML properties are uniforms: a change re-binds them.
    const QMetaObject *mo = metaObject();
    const int slot = metaObject()->indexOfSignal("propertyBindingsChanged()");
    for (int i = staticMetaObject.propertyCount(); i < mo->propertyCount(); ++i) {
        const QMetaProperty p = mo->property(i);
        if (p.hasNotifySignal())
            QMetaObject::connect(this, p.notifySignalIndex(), this, slot);
    }
}

// --- Background -------------------------------------------------------------

KeelBackground::KeelBackground(QQuickItem *parent)
    : KeelSilicaItemBase(parent)
{
    setFlag(ItemHasContents);
    // The opacity is watched only for the software picture (watchOpacity()).
}

bool KeelBackground::setItem(QPointer<QQuickItem> &slot, QMetaObject::Connection &watch, QQuickItem *item,
                             void (KeelBackground::*changed)())
{
    if (slot == item)
        return false;
    disconnect(watch);
    slot = item;
    if (item) {
        watch = connect(item, &QObject::destroyed, this, [this, &slot, &watch, changed] {
            slot = nullptr;
            disconnect(watch);
            emit(this->*changed)();
            update();
        });
    }
    emit(this->*changed)();
    update();
    return true;
}

void KeelBackground::setPatternItem(QQuickItem *item)
{
    setItem(m_patternItem, m_patternWatch, item, &KeelBackground::patternItemChanged);
}

void KeelBackground::setSourceItem(QQuickItem *item)
{
    setItem(m_sourceItem, m_sourceWatch, item, &KeelBackground::sourceItemChanged);
}

void KeelBackground::setTransformItem(QQuickItem *item)
{
    QQuickItem *old = m_transformItem;
    if (!setItem(m_transformItem, m_transformWatch, item, &KeelBackground::transformItemChanged))
        return;
    // The frame follows the transform item's rotation.
    if (old)
        disconnect(old, &QQuickItem::rotationChanged, this, &KeelBackground::repaint);
    if (item)
        connect(item, &QQuickItem::rotationChanged, this, &KeelBackground::repaint);
}

void KeelBackground::setMaterial(KeelBackgroundMaterial *material)
{
    if (m_material == material)
        return;
    disconnect(m_materialWatch);
    for (const QMetaObject::Connection &c : std::as_const(m_materialSignals))
        disconnect(c);
    m_materialSignals.clear();
    m_material = material;
    m_sourcesMaterial = nullptr;  // look the uniforms up again
    if (material) {
        m_materialWatch = connect(material, &QObject::destroyed, this, [this] {
            m_material = nullptr;
            m_sourcesMaterial = nullptr;
            for (const QMetaObject::Connection &c : std::as_const(m_materialSignals))
                disconnect(c);
            m_materialSignals.clear();
            emit materialChanged();
            update();
        });
        m_materialSignals << connect(material, &KeelBackgroundMaterial::materialChanged, this, &KeelBackground::repaint)
                          << connect(material, &KeelBackgroundMaterial::propertyBindingsChanged, this,
                                     &KeelBackground::repaint);
    }
    emit materialChanged();
    update();
}

void KeelBackground::setRadius(qreal radius)
{
    if (m_radius == radius)
        return;
    m_radius = radius;
    emit radiusChanged();
    update();
}

void KeelBackground::setRoundedCorners(int corners)
{
    if (m_roundedCorners == corners)
        return;
    m_roundedCorners = corners;
    emit roundedCornersChanged();
    update();
}

void KeelBackground::setFillMode(FillMode mode)
{
    if (m_fillMode == mode)
        return;
    m_fillMode = mode;
    emit fillModeChanged();
    update();
}

void KeelBackground::watchExtraProperties(QObject *object, QList<QMetaObject::Connection> &connections,
                                          const QMetaObject *base)
{
    const QMetaObject *mo = object->metaObject();
    const int slot = staticMetaObject.indexOfSlot("repaint()");
    for (int i = base->propertyCount(); i < mo->propertyCount(); ++i) {
        const QMetaProperty p = mo->property(i);
        if (p.hasNotifySignal())
            connections << QMetaObject::connect(object, p.notifySignalIndex(), this, slot);
    }
}

void KeelBackground::componentComplete()
{
    KeelSilicaItemBase::componentComplete();
    // The item's own QML properties are uniforms too (KeyboardBackground's
    // color, highlightBackgroundColor).
    watchExtraProperties(this, m_ownProperties, &staticMetaObject);
}

void KeelBackground::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    KeelSilicaItemBase::geometryChange(newGeometry, oldGeometry);
    // The screen-fixed pattern and frame follow the item's place too.
    if (newGeometry != oldGeometry)
        update();
}

namespace {

// Which object gives the uniform `name`: the material's extra property
// first, then the item's (spec P3 Q4: the material wins).
const QObject *uniformOwner(const KeelBackgroundMaterial *material, const KeelBackground *item, const char *name,
                            QMetaProperty *property)
{
    if (material) {
        const QMetaObject *mmo = material->metaObject();
        const int index = mmo->indexOfProperty(name);
        if (index >= KeelBackgroundMaterial::staticMetaObject.propertyCount()) {
            *property = mmo->property(index);
            return material;
        }
    }
    const QMetaObject *mo = item->metaObject();
    const int own = mo->indexOfProperty(name);
    if (own >= KeelBackground::staticMetaObject.propertyCount()) {
        *property = mo->property(own);
        return item;
    }
    return nullptr;
}

} // namespace

QVariant KeelBackground::uniformValue(const char *name) const
{
    QMetaProperty property;
    const QObject *owner = uniformOwner(m_material, this, name, &property);
    return owner ? property.read(owner) : QVariant();
}

QUrl KeelBackground::resolvedUrl(const char *name) const
{
    // A url property resolves against the file that declares it.
    QMetaProperty property;
    const QObject *owner = uniformOwner(m_material, this, name, &property);
    if (!owner)
        return {};
    const QUrl url = property.read(owner).toUrl();
    if (url.isEmpty())
        return {};
    const QQmlContext *context = qmlContext(owner);
    return context ? context->resolvedUrl(url) : url;
}

void KeelBackground::resolveSources(const Program *program)
{
    // The owners and properties of the program's uniforms and samplers,
    // looked up by name once per material, program and shader version.
    if (m_sourcesMaterial == m_material.data() && m_sourcesProgram == program
            && m_sourcesVersion == m_material->version())
        return;
    m_sources.clear();
    auto add = [this](const char *name) {
        QMetaProperty property;
        const QObject *owner = uniformOwner(m_material, this, name, &property);
        m_sources.append(UniformSource { QPointer<const QObject>(owner), property });
    };
    for (const Uniform &u : program->uniforms)
        add(u.name);
    for (const Sampler &s : program->samplers)
        add(s.name);
    m_sourcesMaterial = m_material.data();
    m_sourcesProgram = program;
    m_sourcesVersion = m_material->version();
}

QVariant KeelBackground::sourceValue(int index) const
{
    const UniformSource &s = m_sources.at(index);
    return s.owner ? s.property.read(s.owner) : QVariant();
}

QUrl KeelBackground::sourceUrl(int index) const
{
    const UniformSource &s = m_sources.at(index);
    if (!s.owner)
        return {};
    const QUrl url = s.property.read(s.owner).toUrl();
    if (url.isEmpty())
        return {};
    const QQmlContext *context = qmlContext(s.owner);
    return context ? context->resolvedUrl(url) : url;
}

void KeelBackground::watchOpacity(bool software)
{
    // The software picture carries the opacity (plain or opacity fill); a
    // GPU program gets it from the renderer, with no new node.
    if (software == bool(m_opacityWatch))
        return;
    if (software) {
        m_opacityWatch = connect(this, &QQuickItem::opacityChanged, this, &KeelBackground::repaint);
    } else {
        disconnect(m_opacityWatch);
        m_opacityWatch = {};
    }
}

QVariantMap KeelBackground::_keelPaintStats() const
{
    return { { QStringLiteral("updates"), m_paintUpdates },
             { QStringLiteral("geometry"), m_geometryUploads },
             { QStringLiteral("material"), m_materialUploads } };
}

QImage KeelBackground::patternImage() const
{
    if (!m_patternItem)
        return {};
    const QVariant source = m_patternItem->property("source");
    if (!source.isValid())
        return {};
    QUrl url = source.toUrl();
    if (const QQmlContext *context = qmlContext(m_patternItem))
        url = context->resolvedUrl(url);
    return loadImage(url);
}

qreal KeelBackground::effectiveRadius() const
{
    return m_roundedCorners != 0 && m_radius > 0 ? m_radius : 0;
}

bool KeelBackground::drawable() const
{
    return width() > 0 && height() > 0 && m_material && m_material->isVisible() && m_material->hasShaders();
}

QSizeF KeelBackground::surfaceSize() const
{
    return window() ? QSizeF(window()->size()) : size();
}

QTransform KeelBackground::patternFromItem(const QSizeF &patternSize) const
{
    // 1 texel per screen pixel, tile (0, 0) at the screen centre, y down.
    if (patternSize.width() <= 0 || patternSize.height() <= 0)
        return QTransform(0, 0, 0, 0, 0, 0);
    const QSizeF surface = surfaceSize();
    return affine([&](const QPointF &p) {
        const QPointF s = mapToScene(p);
        return QPointF((s.x() - surface.width() / 2) / patternSize.width(),
                       (s.y() - surface.height() / 2) / patternSize.height());
    });
}

QTransform KeelBackground::transformFromItem() const
{
    const QSizeF surface = surfaceSize();
    const qreal aspect = surface.width() / surface.height();
    // The transform item's axes on the screen (its rotation).
    QPointF ex(1, 0);
    QPointF ey(0, 1);
    if (m_transformItem) {
        const QPointF o = m_transformItem->mapToScene(QPointF(0, 0));
        ex = m_transformItem->mapToScene(QPointF(1, 0)) - o;
        ey = m_transformItem->mapToScene(QPointF(0, 1)) - o;
        const qreal lx = std::hypot(ex.x(), ex.y());
        const qreal ly = std::hypot(ey.x(), ey.y());
        ex = lx > 0 ? ex / lx : QPointF(1, 0);
        ey = ly > 0 ? ey / ly : QPointF(0, 1);
    }
    const qreal scale = m_fillMode == PreserveAspectWidth && aspect >= 1 ? 1 / aspect : 1;
    return affine([&](const QPointF &p) {
        const QPointF s = mapToScene(p);
        // From the screen centre, in units of the screen height.
        const QPointF d((s.x() - surface.width() / 2) / surface.height(),
                        (s.y() - surface.height() / 2) / surface.height());
        const QPointF t(d.x() * ex.x() + d.y() * ex.y() + 0.5, d.x() * ey.x() + d.y() * ey.y() + 0.5);
        return t * scale;
    });
}

QImage KeelBackground::render() const
{
    if (!drawable() || !m_material->program())
        return {};
    const Program *program = m_material->program();
    const int w = qCeil(width());
    const int h = qCeil(height());
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);

    const Rgba color = premultiplied(toColor(uniformValue("color")));
    const Rgba highlight = premultiplied(toColor(uniformValue("highlightBackgroundColor")));
    QImage pattern;
    QImage noise;
    QMatrix4x4 noiseMatrix;
    QTransform patternMatrix;
    QTransform frameMatrix;
    const QSizeF surface = surfaceSize();
    if (program->id == Id::Glass) {
        pattern = patternImage();
        noise = loadImage(resolvedUrl("noiseTexture"));
        noiseMatrix = toMatrix(uniformValue("noiseMatrix"));
        const QSizeF ps = m_material->patternSize();
        patternMatrix = patternFromItem(ps.width() > 0 && ps.height() > 0 ? ps : QSizeF(pattern.size()));
        frameMatrix = transformFromItem();
    }

    const qreal r = effectiveRadius();
    const auto corners = cornerTriangles(m_roundedCorners, width(), height(), r);
    const Edge edge = cornerEdge(r);
    // The plain fill (inherited opacity >= 0.999) of a material without
    // blending writes its pixels opaque; the corner triangles always blend.
    qreal opacity = 1;
    for (const QQuickItem *i = this; i; i = i->parentItem())
        opacity *= i->opacity();
    const bool opaqueFill = !m_material->blending() && opacity >= 0.999;
    // Item -> scene, once for the image (not per pixel).
    const QTransform toScene = itemTransform(nullptr, nullptr);
    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < w; ++x) {
            const QPointF p(x + 0.5, y + 0.5);
            float cover = 1;
            bool inCorner = false;
            if (r > 0) {
                for (const CornerTriangle &c : corners) {
                    // Distances from the corner point along its two edges.
                    const qreal lx = (p.x() - c.corner.x()) * c.xSign;
                    const qreal ly = (p.y() - c.corner.y()) * c.ySign;
                    if (lx >= 0 && ly >= 0 && lx + ly < r) {
                        const qreal k = c.rc / r;
                        const qreal ox = k * (r - lx);
                        const qreal oy = k * (r - ly);
                        cover = coverage(edge, float(ox * ox + oy * oy));
                        inCorner = true;
                        break;
                    }
                }
            }
            if (cover <= 0) {
                line[x] = 0;
                continue;
            }
            Rgba out;
            if (program->id == Id::Color) {
                out = color;
            } else {
                // The glass: gradient, pattern 10 %, noise 3 %, each "over".
                const qreal t = frameMatrix.map(p).y();
                const Rgba gradient = color * float(1 - t) + (color * 0.7f + highlight * 0.3f) * float(t);
                const QPointF uv = patternMatrix.map(p);
                const Rgba pat = sample(pattern, uv.x(), uv.y()) * 0.1f;
                const QPointF scene = toScene.map(p);
                const QVector4D clip(float(2 * scene.x() / surface.width() - 1),
                                     float(1 - 2 * scene.y() / surface.height()), 0, 1);
                const QVector4D n = noiseMatrix * clip;
                const Rgba noi = sample(noise, n.x(), n.y()) * 0.03f;
                out = gradient * (1 - pat.a) + pat;
                out = out * (1 - noi.a) + noi;
            }
            out = out * cover;
            if (opaqueFill && !inCorner)
                out.a = 1;
            auto byte = [](float v) { return qBound(0, qRound(v * 255), 255); };
            line[x] = qRgba(byte(out.r), byte(out.g), byte(out.b), byte(out.a));
        }
    }
    return image;
}

QSGNode *KeelBackground::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    ++m_paintUpdates;
    const Program *program = drawable() ? m_material->program() : nullptr;
    if (drawable() && !program && (m_warnedMaterial != m_material || m_warnedVersion != m_material->version())) {
        m_warnedMaterial = m_material;
        m_warnedVersion = m_material->version();
        qWarning("Background: the material's shaders are not one of Keel's built-in programs (Keel does not "
                 "compile shaders at run time); nothing is drawn");
    }
    if (!program) {
        delete old;
        return nullptr;
    }
    const bool software = !shadersAvailable()
            || window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    watchOpacity(software);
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

    auto *node = static_cast<BackgroundNode *>(old);
    if (node && (node->program != program || node->version != m_material->version() || node->owner != m_material)) {
        delete node;
        node = nullptr;
    }
    if (!node)
        node = new BackgroundNode(program, m_material->version(), m_material);

    // Geometry: the fill (octagon or rectangle) and the corner triangles,
    // new only when the size, the radius or the corners changed.
    const qreal r = effectiveRadius();
    if (node->geometryWidth != width() || node->geometryHeight != height() || node->geometryRadius != r
            || node->geometryCorners != m_roundedCorners) {
        auto setVertices = [](QSGGeometryNode *part, const std::vector<Vertex> &vertices) {
            QSGGeometry *g = part->geometry();
            g->allocate(int(vertices.size()));
            if (!vertices.empty())
                std::memcpy(g->vertexData(), vertices.data(), vertices.size() * sizeof(Vertex));
            part->markDirty(QSGNode::DirtyGeometry);
        };
        setVertices(node->fill, fillVertices(width(), height(), r));
        setVertices(node->corners, cornerVertices(m_roundedCorners, width(), height(), r));
        node->geometryWidth = width();
        node->geometryHeight = height();
        node->geometryRadius = r;
        node->geometryCorners = m_roundedCorners;
        ++m_geometryUploads;
    }
    resolveSources(program);

    // Textures.
    auto blackTexture = [&] {
        if (!node->black) {
            QImage black(1, 1, QImage::Format_ARGB32_Premultiplied);
            black.fill(Qt::black);
            node->black.reset(window()->createTextureFromImage(black));
        }
        return node->black.get();
    };
    std::array<QSGTexture *, 4> textures {};
    QSizeF patternTextureSize;
    const int firstSampler = int(program->uniforms.size());  // in m_sources
    for (std::size_t i = 0; i < program->samplers.size(); ++i) {
        const Sampler &s = program->samplers[i];
        QSGTexture *t = nullptr;
        if (s.source == Source::Pattern && m_patternItem) {
            if (m_patternItem->isTextureProvider()) {
                QSGTextureProvider *provider = m_patternItem->textureProvider();
                connect(provider, &QSGTextureProvider::textureChanged, this, &KeelBackground::repaint,
                        Qt::ConnectionType(Qt::QueuedConnection | Qt::UniqueConnection));
                t = provider->texture();
            }
            if (!t) {
                // An item without a texture yet (a hidden Image): its source.
                const QVariant source = m_patternItem->property("source");
                if (source.isValid() && source.toUrl() != node->patternUrl) {
                    node->patternUrl = source.toUrl();
                    const QImage image = patternImage();
                    node->pattern.reset(image.isNull() ? nullptr : window()->createTextureFromImage(image));
                }
                t = node->pattern.get();
            }
            if (t)
                patternTextureSize = t->textureSize();
        } else if (s.source == Source::Url) {
            const QUrl url = sourceUrl(firstSampler + int(i));
            if (!url.isEmpty()) {
                auto it = node->urlTextures.find(url);
                if (it == node->urlTextures.end()) {
                    const QImage image = loadImage(url);
                    std::shared_ptr<QSGTexture> texture(image.isNull() ? nullptr
                                                                       : window()->createTextureFromImage(image));
                    it = node->urlTextures.insert(url, texture);
                }
                t = it->get();
            }
        }
        textures[s.binding] = t ? t : blackTexture();
    }

    // Uniforms from the properties: read once for the three materials, and
    // a material is marked dirty only when its block, textures, matrices or
    // blending changed.
    const QSizeF ps = m_material->patternSize();
    const QMatrix4x4 pattern(patternFromItem(ps.width() > 0 && ps.height() > 0 ? ps : patternTextureSize));
    const QMatrix4x4 frame(transformFromItem());
    QByteArray block(program->uniformSize, '\0');
    for (std::size_t i = 0; i < program->uniforms.size(); ++i) {
        const Uniform &u = program->uniforms[i];
        switch (u.kind) {
        case Kind::Float: {
            const float value = toFloat(sourceValue(int(i)));
            putFloats(block, u.offset, &value, 1);
            break;
        }
        case Kind::Color: {
            const Rgba c = premultiplied(toColor(sourceValue(int(i))));
            const float values[4] = { c.r, c.g, c.b, c.a };
            putFloats(block, u.offset, values, 4);
            break;
        }
        case Kind::Matrix: {
            const QMatrix4x4 matrix = toMatrix(sourceValue(int(i)));
            putFloats(block, u.offset, matrix.constData(), 16);
            break;
        }
        default:
            break;
        }
    }
    const auto materials = node->materials();
    bool fillChanged = false;
    bool cornersChanged = false;
    for (int part = 0; part < 3; ++part) {
        BackgroundMaterial *m = materials[part];
        const bool corner = part == 2;
        QByteArray uniforms = block;
        for (const Uniform &u : program->uniforms) {
            if (u.kind == Kind::Edge) {
                const Edge e = corner ? cornerEdge(r) : Edge();
                const float values[2] = { e.lo, e.hi };
                putFloats(uniforms, u.offset, values, 2);
            }
        }
        // plain: as Material.blending; opacity and rounded: always.
        const bool blending = m->plain ? m_material->blending() : true;
        if (uniforms == m->uniforms && m->textures == textures && m->patternFromItem == pattern
                && m->transformFromItem == frame && bool(m->flags() & QSGMaterial::Blending) == blending)
            continue;
        m->setFlag(QSGMaterial::Blending, blending);
        m->textures = textures;
        m->patternFromItem = pattern;
        m->transformFromItem = frame;
        m->uniforms = uniforms;
        (corner ? cornersChanged : fillChanged) = true;
    }
    if (fillChanged)
        node->fill->markDirty(QSGNode::DirtyMaterial);
    if (cornersChanged)
        node->corners->markDirty(QSGNode::DirtyMaterial);
    if (fillChanged || cornersChanged)
        ++m_materialUploads;
    return node;
}
