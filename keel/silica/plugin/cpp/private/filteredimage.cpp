// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see filteredimage.h.

#include "filteredimage.h"

#include <QCoreApplication>
#include <QFile>
#include <QHash>
#include <QLoggingCategory>
#include <QPainter>
#include <QQmlContext>
#include <QQmlFile>
#include <QQuickWindow>
#include <QRunnable>
#include <QSGDynamicTexture>
#include <QSGImageNode>
#include <QSGRendererInterface>
#include <QSGTexture>
#include <QSGTextureProvider>
#include <QThreadPool>
#include <QtMath>

#include <atomic>
#include <cmath>
#include <cstring>
#include <functional>
#include <memory>
#include <utility>

#ifdef KEEL_HAVE_RHI
#include <rhi/qrhi.h>
#include <rhi/qshader.h>
#endif

Q_LOGGING_CATEGORY(lcFilters, "keel.background.filters", QtWarningMsg)

namespace keel::filters {

namespace {

// A kernel's fetches: weight 0 at the centre, then weights 2j - 1 and 2j
// folded into one linear fetch at their weighted offset.
void setTaps(Pass &pass, const KeelKernel &kernel)
{
    const int n = kernel.weightCount();
    pass.weight0 = n > 0 ? kernel.weight(0) : 1.f;
    pass.pairs = 0;
    for (int i = 1; i < n && pass.pairs < 8; i += 2) {
        const float a = kernel.weight(i);
        const float b = kernel.weight(i + 1);
        const float c = a + b;
        Tap &t = pass.taps[pass.pairs++];
        // A zero-sum pair adds nothing (native: 0/0 left to the driver).
        t.weight = c;
        t.offset = c != 0 ? (i * a + (i + 1) * b) / c : float(i);
    }
}

Pass axisPass(int axis, const QSize &in, const QSize &out, const KeelKernel &kernel, const QString &name)
{
    Pass p;
    p.axis = axis;
    p.inputSize = in;
    p.outputSize = out;
    p.name = name;
    setTaps(p, kernel);
    return p;
}

void emitPass(Program &program, const Pass &pass)
{
    program.passes.push_back(pass);
}

QSize roundedSize(qreal w, qreal h)
{
    return QSize(qMax(1, qRound(w)), qMax(1, qRound(h)));
}

// The steps from S to T, each at most m (spec B15 pass plan).
std::vector<QSize> stepSizes(const QSize &s, const QSize &t, int m)
{
    std::vector<QSize> chain;
    if (m > 1 && (qint64(m) * t.width() < s.width() || qint64(m) * t.height() < s.height())) {
        qreal f = m;
        for (;;) {
            const QSize i = roundedSize(t.width() * f, t.height() * f);
            if (!(i.width() < s.width() && i.height() < s.height()))
                break;
            chain.insert(chain.begin(), i);
            f *= m;
        }
    } else if (m > 1 && (t.width() > qint64(m) * s.width() || t.height() > qint64(m) * s.height())) {
        qreal f = m;
        for (;;) {
            const QSize i = roundedSize(t.width() / f, t.height() / f);
            if (!(i.width() > s.width() && i.height() > s.height()))
                break;
            chain.insert(chain.begin(), i);
            f *= m;
        }
    }
    chain.push_back(t);
    return chain;
}

qreal ratio(int a, int b)
{
    return a >= b ? qreal(a) / qMax(1, b) : qreal(b) / qMax(1, a);
}

// A Convolution (m = 1, T = S) or a Resize step chain.
void compileSteps(Program &program, QSize &size, const QSize &target, int m, const KeelKernel &kernel,
                  const QString &name)
{
    const bool own = !kernel.isNull();
    QSize cur = size;
    const std::vector<QSize> chain = stepSizes(size, target, m);
    for (std::size_t k = 0; k < chain.size(); ++k) {
        const QSize next = chain[k];
        if (!own && cur == next)
            continue;  // no kernel, no size change: no pass
        KeelKernel kx = kernel;
        KeelKernel ky = kernel;
        if (!own) {
            if (k == 0) {
                const qreal rx = ratio(cur.width(), next.width());
                const qreal ry = ratio(cur.height(), next.height());
                kx = KeelKernel::automatic(rx);
                ky = qFuzzyCompare(rx, ry) ? kx : KeelKernel::automatic(ry);
            } else {
                kx = ky = KeelKernel::automatic(m);
            }
        }
        const QSize mid(next.width(), cur.height());
        emitPass(program, axisPass(0, cur, mid, kx, name));
        // delta: 1 / the pass pair's input size (its height = mid's).
        emitPass(program, axisPass(1, mid, next, ky, name));
        cur = next;
    }
    size = cur;
}

// A ShaderFilter's colour uniform: the QML property, else its default.
float uniform(const QObject *filter, const char *name, float fallback)
{
    bool ok = false;
    const float v = filter->property(name).toFloat(&ok);
    return ok ? v : fallback;
}

void snapshotList(FilterPlan &plan, const QList<KeelAbstractFilter *> &filters);

// One filter's values. A disabled filter, a Convolution without a kernel
// and a ShaderFilter that adds no pass compile to nothing: left out.
void snapshotFilter(FilterPlan &plan, KeelAbstractFilter *filter)
{
    if (!filter || !filter->isEnabled())
        return;
    FilterStep step;
    if (auto *r = qobject_cast<KeelResizeFilter *>(filter)) {
        step.kind = FilterStep::Resize;
        step.size = r->size();
        step.fillMode = r->fillMode();
        step.maximumScaleFactor = r->maximumScaleFactor();
        step.kernel = r->kernel();
        step.name = r->debugName();
    } else if (auto *c = qobject_cast<KeelConvolutionFilter *>(filter)) {
        if (c->kernel().isNull())
            return;
        step.kind = FilterStep::Convolution;
        step.kernel = c->kernel();
    } else if (auto *rep = qobject_cast<KeelRepeatFilter *>(filter)) {
        step.kind = FilterStep::Loop;
        step.repetitions = rep->repetitions();
        snapshotList(step.body, rep->filterList());
    } else if (auto *seq = qobject_cast<KeelSequenceFilter *>(filter)) {
        step.kind = FilterStep::Loop;
        step.repetitions = 1;
        snapshotList(step.body, seq->filterList());
    } else if (auto *shader = qobject_cast<KeelShaderFilter *>(filter)) {
        // Pass-through and a text Keel cannot run add no pass (the latter
        // warned in filters.cpp).
        switch (shader->program()) {
        case KeelShaderFilter::Colour:
            step.kind = FilterStep::Colour;
            step.colour[0] = uniform(shader, "saturationMultiplier", 1);
            step.colour[1] = uniform(shader, "saturationOffset", 0);
            step.colour[2] = uniform(shader, "valueMultiplier", 1);
            step.colour[3] = uniform(shader, "valueOffset", 0);
            break;
        case KeelShaderFilter::Broken:
            step.kind = FilterStep::Magenta;
            break;
        default:
            return;
        }
    } else {
        return;
    }
    plan.push_back(std::move(step));
}

void snapshotList(FilterPlan &plan, const QList<KeelAbstractFilter *> &filters)
{
    for (KeelAbstractFilter *f : filters)
        snapshotFilter(plan, f);
}

void compileList(Program &program, const FilterPlan &plan, QSize &size, bool fold);

// A Sequence (n = 1) or a Repeat (n rounds), unrolled at plan time: each
// round planned from the size the previous one produced (spec B17 Q5).
// The implicit size's fold runs the body once.
void compileLoop(Program &program, const FilterPlan &body, int n, QSize &size, bool fold)
{
    const int rounds = fold ? qMin(n, 1) : n;
    for (int r = 0; r < rounds; ++r)
        compileList(program, body, size, fold);
}

void compileStep(Program &program, const FilterStep &step, QSize &size, bool fold)
{
    if (size.isEmpty())
        return;
    switch (step.kind) {
    case FilterStep::Resize: {
        const QSize want = step.size;
        QSize target = size;
        QString name = QStringLiteral("Convolution");
        if (want.width() > 0 && want.height() > 0) {
            name = step.name;
            if (step.fillMode == KeelFill::PreserveAspectFit)
                target = size.scaled(want, Qt::KeepAspectRatio);
            else if (step.fillMode == KeelFill::PreserveAspectByExpanding)
                target = size.scaled(want, Qt::KeepAspectRatioByExpanding);
            else
                target = want;
            target = target.expandedTo(QSize(1, 1));
        }
        compileSteps(program, size, target, step.maximumScaleFactor, step.kernel, name);
        break;
    }
    case FilterStep::Convolution:
        compileSteps(program, size, size, 1, step.kernel, QStringLiteral("Convolution"));
        break;
    case FilterStep::Loop:
        compileLoop(program, step.body, step.repetitions, size, fold);
        break;
    case FilterStep::Colour:
    case FilterStep::Magenta: {
        // Output = input size.
        Pass p;
        p.inputSize = size;
        p.outputSize = size;
        p.weight0 = 0;
        if (step.kind == FilterStep::Colour) {
            p.kind = Pass::Colour;
            p.name = QStringLiteral("Colour");
            std::memcpy(p.colour, step.colour, sizeof(p.colour));
        } else {
            p.kind = Pass::Magenta;
            p.name = QStringLiteral("ShaderFallback");
        }
        emitPass(program, p);
        break;
    }
    }
}

void compileList(Program &program, const FilterPlan &plan, QSize &size, bool fold)
{
    for (const FilterStep &step : plan)
        compileStep(program, step, size, fold);
}

} // namespace

FilterPlan snapshot(const QList<KeelAbstractFilter *> &filters)
{
    FilterPlan plan;
    snapshotList(plan, filters);
    return plan;
}

Program compile(const FilterPlan &plan, const QSize &inputSize, bool fold)
{
    Program program;
    QSize size = inputSize;
    compileList(program, plan, size, fold);
    program.outputSize = size;
    return program;
}

Program compile(const QList<KeelAbstractFilter *> &filters, const QSize &inputSize, bool fold)
{
    return compile(snapshot(filters), inputSize, fold);
}

namespace {

struct FloatImage {
    int w = 0, h = 0;
    std::vector<float> px;  // RGBA premultiplied, row 0 first
    float *at(int x, int y) { return &px[(std::size_t(y) * w + x) * 4]; }
    const float *at(int x, int y) const { return &px[(std::size_t(y) * w + x) * 4]; }
};

// A linear fetch along one axis at texel coordinate u (texel centres at
// i + 0.5), clamp to edge; the other coordinate is a texel centre.
void fetch(const FloatImage &img, int axis, float u, int other, float *out)
{
    const int len = axis == 0 ? img.w : img.h;
    const float x = u - 0.5f;
    const int i0 = int(std::floor(x));
    const float f = x - float(i0);
    const int a = qBound(0, i0, len - 1);
    const int b = qBound(0, i0 + 1, len - 1);
    const float *pa = axis == 0 ? img.at(a, other) : img.at(other, a);
    const float *pb = axis == 0 ? img.at(b, other) : img.at(other, b);
    for (int c = 0; c < 4; ++c)
        out[c] = pa[c] * (1 - f) + pb[c] * f;
}

// The colour pass on one sample (filter-colour.frag and the ShaderFilter
// text of filters.cpp are the same rule): HSV, S and V scaled + offset and
// clamped, back to rgb; alpha kept.
void runColour(const float *in, const float *u, float *out)
{
    const float r = in[0], g = in[1], b = in[2];
    float v = std::max(r, std::max(g, b));
    const float d = v - std::min(r, std::min(g, b));
    float s = d / (v + 1.0e-6f);
    float h = 0;
    if (d > 1.0e-6f) {
        if (v == r)
            h = (g - b) / d;
        else if (v == g)
            h = 2.f + (b - r) / d;
        else
            h = 4.f + (r - g) / d;
        if (h < 0)
            h += 6.f;
    }
    s = qBound(0.f, u[1] + s * u[0], 1.f);
    v = qBound(0.f, u[3] + v * u[2], 1.f);
    const float i = std::floor(h);
    const float f = h - i;
    const float p = v * (1 - s);
    const float q = v * (1 - s * f);
    const float t = v * (1 - s * (1 - f));
    float rgb[3];
    if (i < 1) {
        rgb[0] = v; rgb[1] = t; rgb[2] = p;
    } else if (i < 2) {
        rgb[0] = q; rgb[1] = v; rgb[2] = p;
    } else if (i < 3) {
        rgb[0] = p; rgb[1] = v; rgb[2] = t;
    } else if (i < 4) {
        rgb[0] = p; rgb[1] = q; rgb[2] = v;
    } else if (i < 5) {
        rgb[0] = t; rgb[1] = p; rgb[2] = v;
    } else {
        rgb[0] = v; rgb[1] = p; rgb[2] = q;
    }
    out[0] = rgb[0];
    out[1] = rgb[1];
    out[2] = rgb[2];
    out[3] = in[3];
}

// A pass at the input size reading one texel per output pixel.
FloatImage runPointPass(const FloatImage &in, const Pass &p, bool opaque)
{
    FloatImage out = in;
    for (int y = 0; y < out.h; ++y) {
        for (int x = 0; x < out.w; ++x) {
            const float *s = in.at(x, y);
            float acc[4];
            if (p.kind == Pass::Colour) {
                runColour(s, p.colour, acc);
            } else {
                // 0.8 opaque magenta + 0.2 the input (native's fallback).
                const float magenta[4] = { 1, 0, 1, 1 };
                for (int c = 0; c < 4; ++c)
                    acc[c] = 0.8f * magenta[c] + 0.2f * s[c];
            }
            float *d = out.at(x, y);
            for (int c = 0; c < 4; ++c)
                d[c] = float(qBound(0, qRound(acc[c] * 255.f), 255)) / 255.f;
            if (opaque)
                d[3] = 1;
        }
    }
    return out;
}

FloatImage runPass(const FloatImage &in, const Pass &p, bool opaque)
{
    if (p.kind != Pass::Blur)
        return runPointPass(in, p, opaque);
    FloatImage out;
    out.w = p.outputSize.width();
    out.h = p.outputSize.height();
    out.px.assign(std::size_t(out.w) * out.h * 4, 0.f);
    const int axis = p.axis;
    const int outLen = axis == 0 ? out.w : out.h;
    const int otherLen = axis == 0 ? out.h : out.w;
    const int inLen = axis == 0 ? in.w : in.h;
    float s[4];
    for (int o = 0; o < otherLen; ++o) {
        for (int i = 0; i < outLen; ++i) {
            const float u = float((i + 0.5) / outLen * inLen);
            float acc[4];
            fetch(in, axis, u, o, s);
            for (int c = 0; c < 4; ++c)
                acc[c] = s[c] * p.weight0;
            for (int k = 0; k < p.pairs; ++k) {
                const Tap &t = p.taps[k];
                float s2[4];
                fetch(in, axis, u + t.offset, o, s);
                fetch(in, axis, u - t.offset, o, s2);
                for (int c = 0; c < 4; ++c)
                    acc[c] += (s[c] + s2[c]) * t.weight;
            }
            float *d = axis == 0 ? out.at(i, o) : out.at(o, i);
            // RGBA8 between passes, as the GPU's targets.
            for (int c = 0; c < 4; ++c)
                d[c] = float(qBound(0, qRound(acc[c] * 255.f), 255)) / 255.f;
            if (opaque)
                d[3] = 1;
        }
    }
    return out;
}

} // namespace

QImage runOnCpu(const QImage &source, const std::vector<Pass> &passes, bool opaque)
{
    if (source.isNull())
        return {};
    const QImage src = source.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    if (passes.empty())
        return opaque ? src.convertToFormat(QImage::Format_RGB32) : src;
    FloatImage img;
    img.w = src.width();
    img.h = src.height();
    img.px.resize(std::size_t(img.w) * img.h * 4);
    for (int y = 0; y < img.h; ++y) {
        const auto *line = reinterpret_cast<const QRgb *>(src.constScanLine(y));
        for (int x = 0; x < img.w; ++x) {
            float *d = img.at(x, y);
            d[0] = qRed(line[x]) / 255.f;
            d[1] = qGreen(line[x]) / 255.f;
            d[2] = qBlue(line[x]) / 255.f;
            d[3] = qAlpha(line[x]) / 255.f;
        }
    }
    for (const Pass &p : passes)
        img = runPass(img, p, opaque);
    // An opaque chain gives a texture without alpha (spec B17 Q4).
    QImage out(img.w, img.h, opaque ? QImage::Format_RGB32 : QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < img.h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < img.w; ++x) {
            const float *s = img.at(x, y);
            auto byte = [](float v) { return qBound(0, qRound(v * 255.f), 255); };
            const int a = byte(s[3]);
            // As sampled: no clamp of rgb to alpha (the colour pass works on
            // premultiplied rgb and copies alpha, spec section 9 B18 Q13; the
            // GPU targets keep such texels too).
            line[x] = qRgba(byte(s[0]), byte(s[1]), byte(s[2]), a);
        }
    }
    return out;
}

} // namespace keel::filters

using namespace keel::filters;

// --- Texture provider --------------------------------------------------------

class KeelFilteredImageProvider : public QSGTextureProvider
{
    Q_OBJECT
public:
    QSGTexture *texture() const override { return m_texture; }
    void setTexture(QSGTexture *texture)
    {
        if (m_texture == texture)
            return;
        m_texture = texture;
        emit textureChanged();
    }

private:
    QSGTexture *m_texture = nullptr;
};

namespace {

// --- The GPU executor --------------------------------------------------------

#ifdef KEEL_HAVE_RHI

// A QRhiTexture shown by the scene graph (the result).
class RhiResultTexture : public QSGTexture
{
public:
    RhiResultTexture(QRhiTexture *texture, const QSize &size, bool alpha)
        : m_texture(texture)
        , m_size(size)
        , m_alpha(alpha)
    {
    }
    qint64 comparisonKey() const override { return qint64(quintptr(m_texture)); }
    QRhiTexture *rhiTexture() const override { return m_texture; }
    QSize textureSize() const override { return m_size; }
    // An opaque chain's result reports no alpha (native: an RGB texture;
    // drawn without blending, spec B17 Q4).
    bool hasAlphaChannel() const override { return m_alpha; }
    bool hasMipmaps() const override { return false; }

private:
    QRhiTexture *m_texture;
    QSize m_size;
    bool m_alpha;
};

// The shared uniform block of qml/shaders/filter*.{vert,frag} (std140).
constexpr int UniformBytes = 112;
// Fragment programs: 4 blur variants by pair count, then colour, magenta.
constexpr int ProgramCount = 6;

int programFor(const Pass &p)
{
    if (p.kind == Pass::Colour)
        return 4;
    if (p.kind == Pass::Magenta)
        return 5;
    return p.pairs <= 1 ? 0 : p.pairs == 2 ? 1 : p.pairs == 3 ? 2 : 3;
}

struct Target {
    QSize size;
    std::unique_ptr<QRhiTexture> texture;
    std::unique_ptr<QRhiRenderPassDescriptor> renderPass;
    std::unique_ptr<QRhiTextureRenderTarget> renderTarget;
    int lastRun = 0;
};

QShader loadShader(const char *name)
{
    QFile f(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/") + QLatin1String(name));
    return f.open(QIODevice::ReadOnly) ? QShader::fromSerialized(f.readAll()) : QShader();
}

#endif // KEEL_HAVE_RHI

// The drawn pieces of a result: (item rect, texture source rect) each.
using Tiles = std::vector<std::pair<QRectF, QRectF>>;
// The pieces for a result of a given size (the item's placement rules).
using Layout = std::function<Tiles(const QSize &)>;

// The item's node: the image node showing the result and, on RHI, the
// executor's resources, run in preprocess() (before the frame's main pass).
class FilterNode : public QSGNode
{
public:
    explicit FilterNode(QQuickWindow *window)
        : m_window(window)
    {
        image = window->createImageNode();
        image->setOwnsTexture(false);
        appendChildNode(image);
#ifdef KEEL_HAVE_RHI
        setFlag(UsePreprocess, true);
        // On the render thread: the source's reports and the frame's end.
        m_watch = std::make_unique<QObject>();
        // A source that changed after this frame's preprocess (another
        // FilteredImage's run): the next frame runs.
        QObject::connect(
                window, &QQuickWindow::afterRendering, m_watch.get(),
                [this] {
                    // Only of an item in this frame: a hidden one has no
                    // preprocess to clear the report, and its window would
                    // draw for ever. It runs when it is shown again.
                    if (std::exchange(m_preprocessed, false) && m_sourceChanged.load())
                        m_window->update();
                },
                Qt::DirectConnection);
#endif
    }
    ~FilterNode() override
    {
        // On the render thread: every texture and target goes here.
#ifdef KEEL_HAVE_RHI
        m_watch.reset();  // no more callbacks
#endif
        if (provider)
            provider->setTexture(nullptr);
#ifdef KEEL_HAVE_RHI
        releaseRhi();
#endif
    }

    QSGImageNode *image = nullptr;
    QPointer<KeelFilteredImageProvider> provider;

    // Shows `texture` (owned by the node when `own`) on every tile node and,
    // when `publish`, through the item's texture provider (a placeholder is
    // not published: consumers see no texture).
    void show(QSGTexture *texture, bool own, bool publish = true)
    {
        std::unique_ptr<QSGTexture> old;
        if (texture != m_owned.get()) {
            old = std::move(m_owned);
            if (own)
                m_owned.reset(texture);
        }
        image->setTexture(texture);
        image->markDirty(QSGNode::DirtyMaterial);
        for (QSGImageNode *tile : m_tiles) {
            tile->setTexture(texture);
            tile->markDirty(QSGNode::DirtyMaterial);
        }
        if (provider)
            provider->setTexture(publish ? texture : nullptr);
        m_shown = publish ? texture->textureSize() : QSize();
        relayout();
        // The last result stays until the next one: a consumer that read it
        // from the provider earlier in this frame still draws it.
        if (old)
            m_retired = std::move(old);
    }

    // A transparent 1 x 1 texture: the image node's texture while nothing
    // is shown (drawn as no piece).
    QSGTexture *placeholder()
    {
        if (!m_placeholder) {
            QImage clear(1, 1, QImage::Format_ARGB32_Premultiplied);
            clear.fill(Qt::transparent);
            m_placeholder.reset(m_window->createTextureFromImage(clear));
        }
        return m_placeholder.get();
    }

    // The GPU path's placement: re-applied for each shown result's size.
    void setLayout(Layout layout) { m_placement = std::move(layout); }
    void relayout()
    {
        if (m_placement)
            setTiles(m_placement(m_shown));
    }

    // The placement as image nodes: `image` draws the first part, extra
    // nodes the rest (the tiling modes: one node per tile or part of one).
    // QSGImageNode's material samples with its own ClampToEdge whatever the
    // texture's wrap mode says, so repeating is done with geometry. No
    // piece: nothing drawn (the node, its run and its texture stay).
    void setTiles(const Tiles &tiles)
    {
        const std::size_t extra = tiles.empty() ? 0 : tiles.size() - 1;
        while (m_tiles.size() > extra) {
            QSGImageNode *tile = m_tiles.back();
            m_tiles.pop_back();
            removeChildNode(tile);
            delete tile;
        }
        if (tiles.empty()) {
            image->setRect(QRectF());
            image->setSourceRect(QRectF());
            image->markDirty(QSGNode::DirtyGeometry);
            return;
        }
        while (m_tiles.size() < extra) {
            QSGImageNode *tile = m_window->createImageNode();
            tile->setOwnsTexture(false);
            tile->setFiltering(QSGTexture::Linear);
            if (image->texture())
                tile->setTexture(image->texture());
            appendChildNode(tile);
            m_tiles.push_back(tile);
        }
        for (std::size_t i = 0; i < tiles.size(); ++i) {
            QSGImageNode *node = i == 0 ? image : m_tiles[i - 1];
            node->setRect(tiles[i].first);
            node->setSourceRect(tiles[i].second);
            node->setFiltering(QSGTexture::Linear);
            node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);
        }
    }

    // The software path / no RHI: a CPU picture.
    void setCpuResult(const QImage &picture)
    {
        show(m_window->createTextureFromImage(picture), true);
    }

#ifdef KEEL_HAVE_RHI
    // What the runs use: the filters' values (empty: unfiltered) and the
    // source, an item's texture provider or the loaded image's texture.
    void schedule(FilterPlan plan, bool itemSource, QSGTextureProvider *source, int version)
    {
        m_plan = std::move(plan);
        if (itemSource != m_itemSource || source != m_sourceProvider.data()) {
            QObject::disconnect(m_sourceWatch);
            m_itemSource = itemSource;
            m_sourceProvider = source;
            // A new texture or picture of the source: this frame's
            // preprocess runs (on the render thread, no queue).
            if (source) {
                m_sourceWatch = QObject::connect(
                        source, &QSGTextureProvider::textureChanged, m_watch.get(),
                        [this] { m_sourceChanged.store(true); }, Qt::DirectConnection);
            }
            m_dirty = true;
        }
        if (version != m_version) {
            m_version = version;
            m_dirty = true;
        }
    }
    void setSourceImage(const QImage &image, int version)
    {
        if (version == m_imageVersion && m_imageTexture)
            return;
        m_imageVersion = version;
        m_imageTexture.reset(image.isNull() ? nullptr : m_window->createTextureFromImage(image));
    }

    // The source texture now (an item's provider may change it any frame).
    QSGTexture *source() const
    {
        if (m_itemSource)
            return m_sourceProvider ? m_sourceProvider->texture() : nullptr;
        return m_imageTexture.get();
    }

    void preprocess() override
    {
        m_preprocessed = true;
        // Before each use of the result, a dynamic source (a layer, a
        // ShaderEffectSource) is asked to update: true = a new picture.
        // A run when that says so, the source reported a change, it is
        // another texture, or the task changed; else the last result stays.
        QSGTexture *src = source();
        bool changed = m_dirty || src != m_lastSource;
        if (auto *dynamic = qobject_cast<QSGDynamicTexture *>(src))
            changed = dynamic->updateTexture() || changed;
        // Read after the update: its own reports are about this picture.
        changed = m_sourceChanged.exchange(false) || changed;
        m_dirty = false;
        m_lastSource = src;
        if (changed)
            run(src);
    }
#endif

private:
    QQuickWindow *m_window;
    std::vector<QSGImageNode *> m_tiles;  // children after `image`
    // Declared before the RHI resources: a result wrapper goes first.
    std::unique_ptr<QSGTexture> m_owned;
    std::unique_ptr<QSGTexture> m_retired;  // the result before m_owned
    std::unique_ptr<QSGTexture> m_placeholder;
    QSize m_shown;  // the shown result's size; empty: nothing drawn
    Layout m_placement;  // the GPU path's; the software path sets its tiles

#ifdef KEEL_HAVE_RHI
    void run(QSGTexture *source);
    Target *acquire(QRhi *rhi, const QSize &size);
    void release(Target *t)
    {
        if (t)
            m_free.push_back(t);
    }
    void releaseRhi()
    {
        m_owned.reset();
        m_retired.reset();
        for (QRhiShaderResourceBindings *s : m_bindings)
            delete s;
        m_bindings.clear();
        m_free.clear();
        m_targets.clear();
        m_result = nullptr;
    }

    std::unique_ptr<QObject> m_watch;  // render thread: the connections' context
    FilterPlan m_plan;
    bool m_itemSource = false;
    QPointer<QSGTextureProvider> m_sourceProvider;
    QMetaObject::Connection m_sourceWatch;
    std::atomic<bool> m_sourceChanged { false };
    bool m_preprocessed = false;  // in this frame
    QSGTexture *m_lastSource = nullptr;  // compared only
    bool m_opaque = false;
    std::unique_ptr<QSGTexture> m_imageTexture;
    int m_imageVersion = -1;
    int m_version = -1;
    bool m_dirty = false;
    int m_run = 0;

    std::vector<std::unique_ptr<Target>> m_targets;
    std::vector<Target *> m_free;
    Target *m_result = nullptr;
    std::unique_ptr<QRhiBuffer> m_vertices;
    std::unique_ptr<QRhiSampler> m_sampler;
    std::vector<std::unique_ptr<QRhiBuffer>> m_uniforms;  // one per pass of a run
    std::vector<QRhiShaderResourceBindings *> m_bindings;
    std::unique_ptr<QRhiShaderResourceBindings> m_layout;
    std::unique_ptr<QRhiRenderPassDescriptor> m_renderPass;  // the pipelines'
    std::unique_ptr<QRhiTexture> m_dummy;
    std::unique_ptr<QRhiGraphicsPipeline> m_pipelines[2][ProgramCount];  // [opaque][program]
    QShader m_vertexShader;
    QShader m_fragmentShaders[ProgramCount];
    bool m_shadersLoaded = false;
#endif
};

#ifdef KEEL_HAVE_RHI

Target *FilterNode::acquire(QRhi *rhi, const QSize &size)
{
    // Most recently used first (the back of the free list).
    for (auto it = m_free.rbegin(); it != m_free.rend(); ++it) {
        if ((*it)->size == size) {
            Target *t = *it;
            m_free.erase(std::next(it).base());
            t->lastRun = m_run;
            return t;
        }
    }
    auto t = std::make_unique<Target>();
    t->size = size;
    t->texture.reset(rhi->newTexture(QRhiTexture::RGBA8, size, 1, QRhiTexture::RenderTarget));
    if (!t->texture->create())
        return nullptr;
    qCDebug(lcFilters) << "Allocated new texture" << size;
    t->renderTarget.reset(rhi->newTextureRenderTarget({ QRhiColorAttachment(t->texture.get()) }));
    t->renderPass.reset(t->renderTarget->newCompatibleRenderPassDescriptor());
    t->renderTarget->setRenderPassDescriptor(t->renderPass.get());
    if (!t->renderTarget->create())
        return nullptr;
    qCDebug(lcFilters) << "Allocated new framebuffer" << size;
    t->lastRun = m_run;
    m_targets.push_back(std::move(t));
    return m_targets.back().get();
}

void FilterNode::run(QSGTexture *source)
{
    // No picture (no texture, or an empty one): nothing shown, nothing
    // published, until the source has one.
    if (!source || source->textureSize().isEmpty()) {
        show(placeholder(), false, false);
        return;
    }
    QSGRendererInterface *ri = m_window->rendererInterface();
    auto *rhi = static_cast<QRhi *>(ri->getResource(m_window, QSGRendererInterface::RhiResource));
    auto *cb = static_cast<QRhiCommandBuffer *>(ri->getResource(m_window, QSGRendererInterface::RhiRedirectCommandBuffer));
    if (!cb) {
        if (auto *sc = static_cast<QRhiSwapChain *>(ri->getResource(m_window, QSGRendererInterface::RhiSwapchainResource)))
            cb = sc->currentFrameCommandBuffer();
    }
    if (!rhi || !cb)
        return;
    // The input of this run: the source texture as it is now (its size,
    // not the source item's; spec 24/12), the passes planned for it.
    const Program program = compile(m_plan, source->textureSize());
    const std::vector<Pass> &passes = program.passes;
    m_opaque = !source->hasAlphaChannel();
    qCDebug(lcFilters) << "Executing program" << passes.size() << "passes";
    ++m_run;
    QRhiResourceUpdateBatch *rub = rhi->nextResourceUpdateBatch();

    // An atlas texture comes out of it (a layer was updated in preprocess).
    QSGTexture *src = source;
    if (src->isAtlasTexture())
        src = src->removedFromAtlas(rub);
    src->commitTextureOperations(rhi, rub);
    QRhiTexture *input = src->rhiTexture();

    // The previous result is free again once this run's is made.
    Target *previous = m_result;
    m_result = nullptr;

    if (!m_shadersLoaded) {
        m_shadersLoaded = true;
        m_vertexShader = loadShader("filter.vert.qsb");
        m_fragmentShaders[0] = loadShader("filter-blur3.frag.qsb");
        m_fragmentShaders[1] = loadShader("filter-blur5.frag.qsb");
        m_fragmentShaders[2] = loadShader("filter-blur7.frag.qsb");
        m_fragmentShaders[3] = loadShader("filter-blur9.frag.qsb");
        m_fragmentShaders[4] = loadShader("filter-colour.frag.qsb");
        m_fragmentShaders[5] = loadShader("filter-magenta.frag.qsb");
    }
    if (!m_vertices) {
        static const float quad[] = { 0, 0, 1, 0, 0, 1, 1, 1 };
        m_vertices.reset(rhi->newBuffer(QRhiBuffer::Immutable, QRhiBuffer::VertexBuffer, sizeof(quad)));
        m_vertices->create();
        rub->uploadStaticBuffer(m_vertices.get(), quad);
        m_sampler.reset(rhi->newSampler(QRhiSampler::Linear, QRhiSampler::Linear, QRhiSampler::None,
                                        QRhiSampler::ClampToEdge, QRhiSampler::ClampToEdge));
        m_sampler->create();
        m_dummy.reset(rhi->newTexture(QRhiTexture::RGBA8, QSize(1, 1)));
        m_dummy->create();
    }
    // This run's bindings replace the last run's (those frames are done
    // with them once this frame is recorded: QRhi releases deferred).
    for (QRhiShaderResourceBindings *s : m_bindings)
        s->deleteLater();
    m_bindings.clear();
    while (m_uniforms.size() < qMax<std::size_t>(1, passes.size())) {
        m_uniforms.emplace_back(rhi->newBuffer(QRhiBuffer::Dynamic, QRhiBuffer::UniformBuffer, UniformBytes));
        m_uniforms.back()->create();
    }
    const auto stages = QRhiShaderResourceBinding::VertexStage | QRhiShaderResourceBinding::FragmentStage;
    if (!m_layout) {
        // The pipelines' layout (every pass's bindings have its shape).
        m_layout.reset(rhi->newShaderResourceBindings());
        m_layout->setBindings({
            QRhiShaderResourceBinding::uniformBuffer(0, stages, m_uniforms[0].get()),
            QRhiShaderResourceBinding::sampledTexture(1, QRhiShaderResourceBinding::FragmentStage, m_dummy.get(),
                                                      m_sampler.get()),
        });
        m_layout->create();
    }
    const float flipY = rhi->isYUpInNDC() == rhi->isYUpInFramebuffer() ? 1.f : -1.f;

    Target *in = nullptr;  // null: the source
    bool ok = input != nullptr;
    for (std::size_t i = 0; ok && i < passes.size(); ++i) {
        const Pass &p = passes[i];
        Target *out = acquire(rhi, p.outputSize);
        if (!out) {
            ok = false;
            break;
        }
        const int variant = programFor(p);
        std::unique_ptr<QRhiGraphicsPipeline> &ps = m_pipelines[m_opaque ? 1 : 0][variant];
        if (!ps) {
            ps.reset(rhi->newGraphicsPipeline());
            ps->setTopology(QRhiGraphicsPipeline::TriangleStrip);
            ps->setShaderStages({ { QRhiShaderStage::Vertex, m_vertexShader },
                                  { QRhiShaderStage::Fragment, m_fragmentShaders[variant] } });
            QRhiVertexInputLayout layout;
            layout.setBindings({ { 2 * sizeof(float) } });
            layout.setAttributes({ { 0, 0, QRhiVertexInputAttribute::Float2, 0 } });
            ps->setVertexInputLayout(layout);
            if (m_opaque) {
                // An opaque source: colour only, into targets cleared opaque.
                QRhiGraphicsPipeline::TargetBlend blend;
                blend.colorWrite = QRhiGraphicsPipeline::R | QRhiGraphicsPipeline::G | QRhiGraphicsPipeline::B;
                ps->setTargetBlends({ blend });
            }
            ps->setShaderResourceBindings(m_layout.get());
            if (!m_renderPass)
                m_renderPass.reset(out->renderTarget->newCompatibleRenderPassDescriptor());
            ps->setRenderPassDescriptor(m_renderPass.get());
            if (!ps->create()) {
                ps.reset();
                ok = false;
                break;
            }
        }
        // The uniform block (qml/shaders/filter*: 112 bytes, std140). Unused
        // pair slots stay weight 0 at offset 0 (spec B17 Q3).
        float u[UniformBytes / 4] = {};
        u[0] = 0;  // sourceRect: the whole input
        u[1] = 0;
        u[2] = 1;
        u[3] = 1;
        if (p.kind == Pass::Blur) {
            u[4] = p.axis == 0 ? 1.f / p.inputSize.width() : 0.f;
            u[5] = p.axis == 1 ? 1.f / p.inputSize.height() : 0.f;
        }
        u[6] = flipY;
        u[7] = p.weight0;
        for (int k = 0; k < p.pairs; ++k) {
            u[8 + k] = p.taps[k].weight;
            u[16 + k] = p.taps[k].offset;
        }
        for (int k = 0; k < 4; ++k)
            u[24 + k] = p.colour[k];
        // Each pass takes its own batch (beginPass consumes the last one).
        if (!rub)
            rub = rhi->nextResourceUpdateBatch();
        rub->updateDynamicBuffer(m_uniforms[i].get(), 0, sizeof(u), u);
        auto *srb = rhi->newShaderResourceBindings();
        srb->setBindings({
            QRhiShaderResourceBinding::uniformBuffer(0, stages, m_uniforms[i].get()),
            QRhiShaderResourceBinding::sampledTexture(1, QRhiShaderResourceBinding::FragmentStage,
                                                      in ? in->texture.get() : input, m_sampler.get()),
        });
        srb->create();
        m_bindings.push_back(srb);

        cb->beginPass(out->renderTarget.get(), m_opaque ? QColor(Qt::black) : QColor(Qt::transparent), { 1.0f, 0 },
                      rub);
        rub = nullptr;
        cb->setGraphicsPipeline(ps.get());
        cb->setViewport({ 0, 0, float(p.outputSize.width()), float(p.outputSize.height()) });
        cb->setShaderResources(srb);
        const QRhiCommandBuffer::VertexInput vbuf(m_vertices.get(), 0);
        cb->setVertexInput(0, 1, &vbuf);
        cb->draw(4);
        cb->endPass();
        release(in);
        in = out;
    }
    if (rub)
        cb->resourceUpdate(rub);
    qCDebug(lcFilters) << "Filter instructions executed";

    if (ok && in) {
        m_result = in;
    } else if (!ok) {
        // Keep showing the last result.
        release(in);
        m_result = previous;
        previous = nullptr;
    }
    release(previous);
    // At most 8 free targets kept, the most recently used.
    while (m_free.size() > 8) {
        Target *dead = m_free.front();
        m_free.erase(m_free.begin());
        for (auto t = m_targets.begin(); t != m_targets.end(); ++t) {
            if (t->get() == dead) {
                m_targets.erase(t);
                break;
            }
        }
    }
    if (ok && in)
        show(new RhiResultTexture(in->texture.get(), in->size, !m_opaque), true);
    else if (ok)
        show(source, false);  // no pass: the source as it is
    qCDebug(lcFilters) << "Filter program complete";
}

#endif // KEEL_HAVE_RHI

QImage loadImage(const QUrl &url)
{
    QImage image;
    const QString file = QQmlFile::urlToLocalFileOrQrc(url);
    if (!file.isEmpty() && image.load(file))
        image = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    return image;
}

} // namespace

// --- FilteredImage -----------------------------------------------------------

KeelFilteredImage::KeelFilteredImage(QQuickItem *parent)
    : QQuickImageBase(parent)
{
    setFlag(ItemHasContents);
}

KeelFilteredImage::~KeelFilteredImage()
{
    // Without a window no render thread uses the provider any more
    // (releaseResources() hands it to the render thread otherwise).
    delete m_provider;
}

void KeelFilteredImage::applyFiltering(bool filtering)
{
    if (m_filtering == filtering)
        return;
    m_filtering = filtering;
    emit filteringChanged();
    contentChanged();
}

void KeelFilteredImage::setFiltering(bool filtering)
{
    m_filteringWritten = true;
    applyFiltering(filtering);
}

QQmlListProperty<KeelAbstractFilter> KeelFilteredImage::filters()
{
    return { this, nullptr, &appendFilter, &filterCount, &filterAt, &clearFilters };
}

void KeelFilteredImage::appendFilter(QQmlListProperty<KeelAbstractFilter> *list, KeelAbstractFilter *filter)
{
    auto *self = static_cast<KeelFilteredImage *>(list->object);
    if (!filter)
        return;
    self->m_filters.append(filter);
    connect(filter, &KeelAbstractFilter::filterChanged, self, &KeelFilteredImage::contentChanged);
    connect(filter, &QObject::destroyed, self, [self, filter] {
        self->m_filters.removeAll(filter);
        emit self->filtersChanged();
        self->contentChanged();
    });
    emit self->filtersChanged();
    self->contentChanged();
}

qsizetype KeelFilteredImage::filterCount(QQmlListProperty<KeelAbstractFilter> *list)
{
    return static_cast<KeelFilteredImage *>(list->object)->m_filters.size();
}

KeelAbstractFilter *KeelFilteredImage::filterAt(QQmlListProperty<KeelAbstractFilter> *list, qsizetype index)
{
    return static_cast<KeelFilteredImage *>(list->object)->m_filters.value(index);
}

void KeelFilteredImage::clearFilters(QQmlListProperty<KeelAbstractFilter> *list)
{
    auto *self = static_cast<KeelFilteredImage *>(list->object);
    for (KeelAbstractFilter *f : std::as_const(self->m_filters))
        disconnect(f, nullptr, self, nullptr);
    self->m_filters.clear();
    emit self->filtersChanged();
    self->contentChanged();
}

void KeelFilteredImage::setSourceItem(QQuickItem *item)
{
    if (m_sourceItem == item)
        return;
    for (const QMetaObject::Connection &c : std::as_const(m_sourceWatch))
        disconnect(c);
    m_sourceWatch.clear();
    m_sourceItem = item;
    if (item) {
        m_sourceWatch << connect(item, &QObject::destroyed, this, [this] {
            m_sourceItem = nullptr;
            emit sourceItemChanged();
            contentChanged();
        });
        m_sourceWatch << connect(item, &QQuickItem::implicitWidthChanged, this, &KeelFilteredImage::contentChanged);
        m_sourceWatch << connect(item, &QQuickItem::implicitHeightChanged, this, &KeelFilteredImage::contentChanged);
    }
    emit sourceItemChanged();
    contentChanged();
}

void KeelFilteredImage::setFillMode(FillMode mode)
{
    if (m_fillMode == mode)
        return;
    m_fillMode = mode;
    emit fillModeChanged();
    polish();
    update();
}

void KeelFilteredImage::setHorizontalAlignment(HAlignment alignment)
{
    if (m_horizontalAlignment == alignment)
        return;
    m_horizontalAlignment = alignment;
    emit horizontalAlignmentChanged();
    update();
}

void KeelFilteredImage::setVerticalAlignment(VAlignment alignment)
{
    if (m_verticalAlignment == alignment)
        return;
    m_verticalAlignment = alignment;
    emit verticalAlignmentChanged();
    update();
}

QSGTextureProvider *KeelFilteredImage::textureProvider() const
{
    // On the render thread (the spec's FilteredImageTextureProvider).
    if (!m_provider)
        m_provider = new KeelFilteredImageProvider;
    return m_provider;
}

void KeelFilteredImage::invalidateSceneGraph()
{
    // The node (and with it every texture and target) is deleted by the
    // scene graph; the next frame starts again.
    ++m_contentVersion;
    m_cpuVersion = -1;
    m_hasNode = false;
    update();
}

void KeelFilteredImage::sourceTextureChanged()
{
    // Awaiting the source item's first texture: a frame makes the node.
    // A node reads the provider itself at each frame.
    if (!m_hasNode)
        update();
}

void KeelFilteredImage::releaseResources()
{
    // The provider lives on the render thread: it goes there.
    if (m_provider) {
        if (QQuickWindow *w = window()) {
            w->scheduleRenderJob(QRunnable::create([p = m_provider] { delete p; }), QQuickWindow::NoStage);
            m_provider = nullptr;
        }
    }
    invalidateSceneGraph();
}

void KeelFilteredImage::itemChange(ItemChange change, const ItemChangeData &value)
{
    if (change == ItemSceneChange && value.window)
        connect(value.window, &QQuickWindow::sceneGraphInvalidated, this, &KeelFilteredImage::invalidateSceneGraph,
                Qt::UniqueConnection);
    // Until written, `filtering` follows the visibility.
    if (change == ItemVisibleHasChanged && !m_filteringWritten)
        applyFiltering(isVisible());
    QQuickImageBase::itemChange(change, value);
}

void KeelFilteredImage::contentChanged()
{
    ++m_contentVersion;
    polish();
    update();
}

void KeelFilteredImage::pixmapChange()
{
    QQuickImageBase::pixmapChange();
    m_image = image();
    if (!m_image.isNull() && m_image.format() != QImage::Format_ARGB32_Premultiplied
        && m_image.format() != QImage::Format_RGB32)
        m_image = m_image.convertToFormat(m_image.hasAlphaChannel() ? QImage::Format_ARGB32_Premultiplied
                                                                    : QImage::Format_RGB32);
    ++m_imageVersion;
    contentChanged();
}

QSize KeelFilteredImage::sourceSize() const
{
    // A source item's implicit size may be 0 x 0 (a ShaderEffectSource):
    // a valid, empty source; the runs take its texture's size.
    if (m_sourceItem && m_sourceItem->isTextureProvider())
        return QSize(qRound(m_sourceItem->implicitWidth()), qRound(m_sourceItem->implicitHeight()));
    return m_image.isNull() ? QSize() : m_image.size();
}

QSize KeelFilteredImage::outputSize() const
{
    const QSize source = sourceSize();
    if (!source.isValid())
        return QSize(-1, -1);
    if (!m_filtering || source.isEmpty())
        return source;
    // One fold: a Repeat's body counts once (spec B17 Q5).
    return compile(m_filters, source, true).outputSize;
}

void KeelFilteredImage::updatePolish()
{
    QQuickImageBase::updatePolish();
    // The implicit size: the source's through the filters' size rule.
    const QSize size = outputSize();
    setImplicitSize(size.width(), size.height());
}

void KeelFilteredImage::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickImageBase::geometryChange(newGeometry, oldGeometry);
    // A resize redraws; it does not re-run the filters.
    if (newGeometry.size() != oldGeometry.size())
        update();
}

namespace {

struct Placement {
    QRectF rect;        // item coordinates
    QRectF sourceRect;  // texture pixels (beyond the texture on tiled axes)
    bool repeatX = false;
    bool repeatY = false;
};

// The spec's drawing rules for an item W x H and a result w x h.
Placement place(int mode, int hAlign, int vAlign, qreal W, qreal H, qreal w, qreal h)
{
    using F = KeelFilteredImage;
    Placement p;
    p.rect = QRectF(0, 0, W, H);
    p.sourceRect = QRectF(0, 0, w, h);
    auto alignX = [&](qreal free) {
        return hAlign == F::AlignLeft ? 0 : hAlign == F::AlignRight ? free : free / 2;
    };
    auto alignY = [&](qreal free) {
        return vAlign == F::AlignTop ? 0 : vAlign == F::AlignBottom ? free : free / 2;
    };
    switch (mode) {
    case F::PreserveAspectFit:
    case F::PreserveAspectCrop: {
        const qreal s = mode == F::PreserveAspectFit ? qMin(W / w, H / h) : qMax(W / w, H / h);
        const QSizeF size(w * s, h * s);
        p.rect = QRectF(QPointF(alignX(W - size.width()), alignY(H - size.height())), size);
        break;
    }
    case F::Pad:
        p.rect = QRectF(QPointF(alignX(W - w), alignY(H - h)), QSizeF(w, h));
        break;
    case F::Tile:
    case F::TileVertically:
    case F::TileHorizontally: {
        // A tiled axis repeats W / w times; the alignment shifts the
        // texture origin by (1 - repeats), or half of it.
        p.repeatX = mode != F::TileVertically;
        p.repeatY = mode != F::TileHorizontally;
        if (p.repeatX) {
            const qreal n = W / w;
            p.sourceRect.setX(alignX(1 - n) * w);
            p.sourceRect.setWidth(n * w);
        }
        if (p.repeatY) {
            const qreal n = H / h;
            p.sourceRect.setY(alignY(1 - n) * h);
            p.sourceRect.setHeight(n * h);
        }
        break;
    }
    default:
        break;
    }
    return p;
}

// The software path's tiling: the item-sized picture of a tiled result.
QImage tiled(const QImage &result, const Placement &p)
{
    const QSize size(qMax(1, qCeil(p.rect.width())), qMax(1, qCeil(p.rect.height())));
    QImage out(size, QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter painter(&out);
    painter.setRenderHint(QPainter::SmoothPixmapTransform);
    QBrush brush(result);
    // item = (texture - sourceRect.topLeft) * (rect size / sourceRect size)
    const qreal sx = p.rect.width() / p.sourceRect.width();
    const qreal sy = p.rect.height() / p.sourceRect.height();
    QTransform t;
    t.scale(sx, sy);
    t.translate(-p.sourceRect.x(), -p.sourceRect.y());
    brush.setTransform(t);
    painter.fillRect(QRectF(QPointF(0, 0), size), brush);
    return out;
}

// One axis of a placement as pieces: item start/end and texture start/end.
// A repeated axis is cut at every tile edge, each piece mapped into the
// texture (0 .. texLen); otherwise the whole span is one piece.
struct Piece {
    qreal item0, item1, src0, src1;
};

std::vector<Piece> axisPieces(qreal itemPos, qreal itemLen, qreal src0, qreal srcLen, qreal texLen, bool repeat)
{
    if (!repeat || texLen <= 0 || srcLen <= 0)
        return { { itemPos, itemPos + itemLen, src0, src0 + srcLen } };
    std::vector<Piece> out;
    const qreal scale = itemLen / srcLen;
    const qreal end = src0 + srcLen;
    // At most 4096 pieces per axis (a huge item over a 1 px result).
    for (qreal k = std::floor(src0 / texLen); k * texLen < end && out.size() < 4096; k += 1) {
        const qreal a = qMax(src0, k * texLen);
        const qreal b = qMin(end, (k + 1) * texLen);
        if (b <= a)
            continue;
        out.push_back({ itemPos + (a - src0) * scale, itemPos + (b - src0) * scale, a - k * texLen,
                        b - k * texLen });
    }
    return out;
}

// The GPU path's tiling: (item rect, texture source rect) per tile piece.
std::vector<std::pair<QRectF, QRectF>> tilePieces(const Placement &p, const QSize &texture)
{
    const std::vector<Piece> xs = axisPieces(p.rect.x(), p.rect.width(), p.sourceRect.x(), p.sourceRect.width(),
                                             texture.width(), p.repeatX);
    const std::vector<Piece> ys = axisPieces(p.rect.y(), p.rect.height(), p.sourceRect.y(), p.sourceRect.height(),
                                             texture.height(), p.repeatY);
    std::vector<std::pair<QRectF, QRectF>> out;
    out.reserve(xs.size() * ys.size());
    for (const Piece &y : ys) {
        for (const Piece &x : xs) {
            out.push_back({ QRectF(QPointF(x.item0, y.item0), QPointF(x.item1, y.item1)),
                            QRectF(QPointF(x.src0, y.src0), QPointF(x.src1, y.src1)) });
        }
    }
    return out;
}

} // namespace

QSGNode *KeelFilteredImage::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    auto *node = static_cast<FilterNode *>(old);
    QQuickWindow *win = window();
#ifdef KEEL_HAVE_RHI
    const bool software = win->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    const bool gpu = !software && QFile::exists(QStringLiteral(":/qt/qml/Sailfish/Silica/shaders/filter.vert.qsb"));
#else
    [[maybe_unused]] const bool gpu = false;
#endif

    // The placement of a result of `output` in the item. At W or H <= 0 no
    // piece is drawn, but the node, its runs and the texture provider stay
    // (a zero-sized FilteredImage is a working texture source; spec 24/12).
    const qreal W = width();
    const qreal H = height();
    const int mode = m_fillMode;
    const int hAlign = m_horizontalAlignment;
    const int vAlign = m_verticalAlignment;
    const bool drawn = W > 0 && H > 0;
    // The provider exists before the node needs it (a consumer may ask
    // for it later in this sync).
    auto *provider = static_cast<KeelFilteredImageProvider *>(textureProvider());
    const bool itemSource = m_sourceItem && m_sourceItem->isTextureProvider();

#ifdef KEEL_HAVE_RHI
    if (gpu) {
        // The source: the item's texture provider (its texture is read at
        // each run, its size is the input size), else the loaded image.
        QSGTextureProvider *sourceProvider = itemSource ? m_sourceItem->textureProvider() : nullptr;
        if (sourceProvider) {
            // Only while there is no node (a texture is awaited); a node
            // follows the provider itself, in the same frame.
            connect(sourceProvider, &QSGTextureProvider::textureChanged, this,
                    &KeelFilteredImage::sourceTextureChanged,
                    Qt::ConnectionType(Qt::QueuedConnection | Qt::UniqueConnection));
        }
        const bool ready = itemSource ? sourceProvider && sourceProvider->texture() : !m_image.isNull();
        if (!ready) {
            delete node;
            m_hasNode = false;
            return nullptr;
        }
        if (!node)
            node = new FilterNode(win);
        node->provider = provider;
        if (!itemSource)
            node->setSourceImage(m_image, m_imageVersion);
        node->schedule(m_filtering ? snapshot(m_filters) : FilterPlan(), itemSource, sourceProvider,
                       m_contentVersion);
        node->setLayout([=](const QSize &output) -> Tiles {
            if (!drawn || output.isEmpty())
                return {};
            // The result texture has the output size: tiles are cut by it.
            return tilePieces(::place(mode, hAlign, vAlign, W, H, output.width(), output.height()), output);
        });
        // The image node needs a texture for its geometry; preprocess puts
        // the result there before this frame draws.
        if (!node->image->texture())
            node->show(node->placeholder(), false, false);
        node->relayout();
        m_hasNode = true;
        return node;
    }
#endif

    // The software path. The scene graph cannot read an item's texture: an
    // Image source item's own source instead; its picture is the input.
    QImage cpuSource = m_image;
    if (itemSource) {
        const QVariant source = m_sourceItem->property("source");
        QUrl url = source.toUrl();
        if (const QQmlContext *context = qmlContext(m_sourceItem))
            url = context->resolvedUrl(url);
        cpuSource = source.isValid() ? loadImage(url) : QImage();
    }
    if (cpuSource.isNull()) {
        delete node;
        m_hasNode = false;
        return nullptr;
    }
    const QSize inputSize = cpuSource.size();
    const Program program = m_filtering ? compile(m_filters, inputSize) : Program { {}, inputSize };
    const QSize output = program.outputSize;
    const Placement place = drawn ? ::place(mode, hAlign, vAlign, W, H, output.width(), output.height()) : Placement {};
    if (!node)
        node = new FilterNode(win);
    node->provider = provider;
    m_hasNode = true;
    // The result, and for the tiling modes its tiled picture.
    const int version = m_contentVersion;
    const bool tiling = drawn && (place.repeatX || place.repeatY);
    if (m_cpuVersion != version || tiling) {
        m_cpuVersion = version;
        const bool opaque = !cpuSource.hasAlphaChannel();
        QImage result = runOnCpu(cpuSource, program.passes, opaque);
        if (tiling)
            result = tiled(result, place);
        node->setCpuResult(result);
    }
    if (!drawn) {
        node->setTiles({});
        return node;
    }
    // A tiled picture is item-sized: all of it fills the item.
    const QSize shown = node->image->texture()->textureSize();
    node->setTiles({ { place.rect, tiling ? QRectF(QPointF(0, 0), shown) : place.sourceRect } });
    // The result is always sampled linearly (setTiles); the software
    // renderer keeps a node's bounds until it is marked dirty (setTiles
    // marks every node): a new placement repaints.
    return node;
}

#include "filteredimage.moc"
