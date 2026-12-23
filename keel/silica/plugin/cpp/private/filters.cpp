// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see filters.h.

#include "filters.h"

#include <QMetaProperty>
#include <QRegularExpression>
#include <QtMath>

#include <cmath>

// --- Kernel -----------------------------------------------------------------

class KeelKernelData : public QSharedData
{
public:
    std::array<float, KeelKernel::MaximumWeights> weights {};
    int count = 0;
};

KeelKernel::KeelKernel()
    : d(new KeelKernelData)
{
}

KeelKernel::KeelKernel(const KeelKernel &other) = default;
KeelKernel &KeelKernel::operator=(const KeelKernel &other) = default;
KeelKernel::~KeelKernel() = default;

KeelKernel KeelKernel::fromWeights(const float *weights, int count)
{
    // Always 17 weights (SampleSize33), the values as given.
    KeelKernel k;
    k.d->count = MaximumWeights;
    const int n = qBound(0, count, int(MaximumWeights));
    for (int i = 0; i < n; ++i)
        k.d->weights[i] = weights[i];
    return k;
}

KeelKernel KeelKernel::gaussian(int sampleSize, qreal deviation)
{
    const int size = qBound(int(KeelKernelPrivate::SampleSize5), sampleSize, int(KeelKernelPrivate::SampleSize33));
    const int n = KeelKernelPrivate::weightCountForSampleSize(size);
    // Deviation 0: derived from the size.
    const float sigma = deviation > 0 ? float(deviation) : float(n + 1) * 0.6f;
    // r_i = exp(-i^2 / (2 sigma^2)), in float; the 1 / (sigma sqrt(2 pi))
    // factor (sqrt(2 pi) = 2.5066282746310002) cancels in the normalisation.
    KeelKernel k;
    float sum = 0;
    for (int i = 0; i < n; ++i) {
        const float r = std::exp(-float(i * i) / (2 * sigma * sigma));
        k.d->weights[i] = r;
        sum += i == 0 ? r : 2 * r;
    }
    for (int i = 0; i < n; ++i)
        k.d->weights[i] /= sum;
    k.d->count = n;
    return k;
}

KeelKernel KeelKernel::automatic(qreal deviation)
{
    return gaussian(KeelKernelPrivate::sampleSizeForDeviation(deviation), deviation);
}

int KeelKernel::weightCount() const
{
    return d->count;
}

int KeelKernel::sampleSize() const
{
    // count = (samples + 1) / 2, SampleSize5 (3 weights) = 0.
    return d->count == 0 ? 0 : (d->count - 3) / 2;
}

float KeelKernel::weight(int i) const
{
    return i >= 0 && i < d->count ? d->weights[i] : 0.f;
}

QList<qreal> KeelKernel::weightList() const
{
    QList<qreal> out;
    out.reserve(d->count);
    for (int i = 0; i < d->count; ++i)
        out << qreal(d->weights[i]);
    return out;
}

QString KeelKernel::toString() const
{
    QStringList parts;
    for (int i = 0; i < d->count; ++i)
        parts << QString::number(d->weights[i]);
    return QStringLiteral("Kernel(") + parts.join(QStringLiteral(", ")) + QLatin1Char(')');
}

bool operator==(const KeelKernel &a, const KeelKernel &b)
{
    return a.d == b.d || (a.d->count == b.d->count && a.d->weights == b.d->weights);
}

// --- KernelPrivate ----------------------------------------------------------

KeelKernelPrivate::KeelKernelPrivate(QObject *parent)
    : QObject(parent)
{
}

int KeelKernelPrivate::weightCountForSampleSize(int size)
{
    // The spec's table: 3, 5, ..., 17 = (samples + 1) / 2.
    return size >= SampleSize5 && size <= SampleSize33 ? 3 + 2 * size : 0;
}

int KeelKernelPrivate::sampleSizeForDeviation(qreal deviation)
{
    const int wanted = int(std::trunc(deviation / 0.6)) - 1;
    for (int s = SampleSize5; s <= SampleSize29; ++s) {
        if (weightCountForSampleSize(s) >= wanted)
            return s;
    }
    return SampleSize33;
}

KeelKernel KeelKernelPrivate::gaussian(int sampleSize, qreal deviation)
{
    return KeelKernel::gaussian(sampleSize, deviation);
}

KeelKernel KeelKernelPrivate::gaussian(int sampleSize)
{
    return KeelKernel::gaussian(sampleSize, 0);
}

KeelKernel KeelKernelPrivate::fromWeights(const QJSValue &weights)
{
    std::array<float, KeelKernel::MaximumWeights> w {};
    const int length = qBound(0, weights.property(QStringLiteral("length")).toInt(), int(KeelKernel::MaximumWeights));
    for (int i = 0; i < length; ++i)
        w[i] = float(weights.property(quint32(i)).toNumber());
    return KeelKernel::fromWeights(w.data(), length);
}

// --- AbstractFilter ---------------------------------------------------------

KeelAbstractFilter::KeelAbstractFilter(QObject *parent)
    : QObject(parent)
{
}

void KeelAbstractFilter::setEnabled(bool enabled)
{
    if (m_enabled == enabled)
        return;
    m_enabled = enabled;
    emit enabledChanged();
    emit filterChanged();
}

void KeelAbstractFilter::componentComplete()
{
}

void KeelAbstractFilter::watchExtraProperties(const QMetaObject *base)
{
    const QMetaObject *mo = metaObject();
    const int signal = staticMetaObject.indexOfSignal("filterChanged()");
    for (int i = base->propertyCount(); i < mo->propertyCount(); ++i) {
        const QMetaProperty p = mo->property(i);
        if (p.hasNotifySignal())
            QMetaObject::connect(this, p.notifySignalIndex(), this, signal);
    }
}

// --- ConvolutionFilter ------------------------------------------------------

KeelConvolutionFilter::KeelConvolutionFilter(QObject *parent)
    : KeelAbstractFilter(parent)
{
}

void KeelConvolutionFilter::setKernel(const KeelKernel &kernel)
{
    if (m_kernel == kernel)
        return;
    m_kernel = kernel;
    emit kernelChanged();
    emit filterChanged();
}

// --- ResizeFilter -----------------------------------------------------------

KeelResizeFilter::KeelResizeFilter(QObject *parent)
    : KeelConvolutionFilter(parent)
{
}

void KeelResizeFilter::setSize(const QSize &size)
{
    if (m_size == size)
        return;
    m_size = size;
    emit sizeChanged();
    emit filterChanged();
}

void KeelResizeFilter::setFillMode(int mode)
{
    if (m_fillMode == mode)
        return;
    m_fillMode = mode;
    emit fillModeChanged();
    emit filterChanged();
}

void KeelResizeFilter::setMaximumScaleFactor(int factor)
{
    if (m_maximumScaleFactor == factor)
        return;
    m_maximumScaleFactor = factor;
    emit maximumScaleFactorChanged();
    emit filterChanged();
}

QString KeelResizeFilter::debugName() const
{
    switch (m_fillMode) {
    case KeelFill::PreserveAspectFit:
        return QStringLiteral("ResizePreserveAspectFit");
    case KeelFill::PreserveAspectByExpanding:
        return QStringLiteral("ResizePreseveAspectExpanding");
    default:
        return QStringLiteral("ResizeStretch");
    }
}

// --- SequenceFilter ---------------------------------------------------------

KeelSequenceFilter::KeelSequenceFilter(QObject *parent)
    : KeelAbstractFilter(parent)
{
}

QQmlListProperty<KeelAbstractFilter> KeelSequenceFilter::filters()
{
    return { this, nullptr, &appendFilter, &filterCount, &filterAt, &clearFilters };
}

void KeelSequenceFilter::appendFilter(QQmlListProperty<KeelAbstractFilter> *list, KeelAbstractFilter *filter)
{
    auto *self = static_cast<KeelSequenceFilter *>(list->object);
    if (!filter)
        return;
    self->m_filters.append(filter);
    connect(filter, &KeelAbstractFilter::filterChanged, self, &KeelAbstractFilter::filterChanged);
    connect(filter, &QObject::destroyed, self, [self, filter] {
        self->m_filters.removeAll(filter);
        emit self->filtersChanged();
        emit self->filterChanged();
    });
    emit self->filtersChanged();
    emit self->filterChanged();
}

qsizetype KeelSequenceFilter::filterCount(QQmlListProperty<KeelAbstractFilter> *list)
{
    return static_cast<KeelSequenceFilter *>(list->object)->m_filters.size();
}

KeelAbstractFilter *KeelSequenceFilter::filterAt(QQmlListProperty<KeelAbstractFilter> *list, qsizetype index)
{
    return static_cast<KeelSequenceFilter *>(list->object)->m_filters.value(index);
}

void KeelSequenceFilter::clearFilters(QQmlListProperty<KeelAbstractFilter> *list)
{
    auto *self = static_cast<KeelSequenceFilter *>(list->object);
    for (KeelAbstractFilter *f : std::as_const(self->m_filters))
        disconnect(f, nullptr, self, nullptr);
    self->m_filters.clear();
    emit self->filtersChanged();
    emit self->filterChanged();
}

// --- RepeatFilter -----------------------------------------------------------

KeelRepeatFilter::KeelRepeatFilter(QObject *parent)
    : KeelSequenceFilter(parent)
{
}

void KeelRepeatFilter::setRepetitions(int repetitions)
{
    repetitions = qMax(1, repetitions);
    if (m_repetitions == repetitions)
        return;
    m_repetitions = repetitions;
    emit repetitionsChanged();
    emit filterChanged();
}

// --- ShaderFilter -----------------------------------------------------------

KeelShaderFilter::KeelShaderFilter(QObject *parent)
    : KeelAbstractFilter(parent)
    , m_vertexShader(defaultVertexShader())
    , m_fragmentShader(defaultFragmentShader())
{
}

// Keel's own pass-through, from the spec's words: `position` (clip space)
// and `textureCoord` in, `sourceCoord` out; `sourceTexture` read there.
QString KeelShaderFilter::defaultVertexShader()
{
    return QStringLiteral("attribute highp vec4 position;\n"
                          "attribute highp vec2 textureCoord;\n"
                          "varying highp vec2 sourceCoord;\n"
                          "void main() {\n"
                          "    sourceCoord = textureCoord;\n"
                          "    gl_Position = position;\n"
                          "}\n");
}

QString KeelShaderFilter::defaultFragmentShader()
{
    return QStringLiteral("uniform lowp sampler2D sourceTexture;\n"
                          "varying highp vec2 sourceCoord;\n"
                          "void main() {\n"
                          "    gl_FragColor = texture2D(sourceTexture, sourceCoord);\n"
                          "}\n");
}

// Keel's colour pass, written from the spec's words (6-background-gpu.adoc
// section 9, B17 Q6): the sample's rgb to HSV (hexcone: V = max, S =
// (V - min) / V, H by sector; small epsilons avoid 0/0), S and V scaled and
// offset, clamped to [0, 1], back to rgb; alpha kept. It works on the texel
// as sampled, i.e. premultiplied rgb, with no unpremultiply before and no
// re-premultiply after (spec section 9 B18 Q13). background/GlassBlur.qml
// passes this same text (compared whitespace-simplified); runColour() in
// filteredimage.cpp and qml/shaders/filter-colour.frag are the same rule.
QString KeelShaderFilter::colourFragmentShader()
{
    return QStringLiteral("uniform lowp sampler2D sourceTexture;\n"
                          "uniform highp float saturationMultiplier;\n"
                          "uniform highp float saturationOffset;\n"
                          "uniform highp float valueMultiplier;\n"
                          "uniform highp float valueOffset;\n"
                          "varying highp vec2 sourceCoord;\n"
                          "void main() {\n"
                          "    lowp vec4 c = texture2D(sourceTexture, sourceCoord);\n"
                          "    highp float v = max(c.r, max(c.g, c.b));\n"
                          "    highp float d = v - min(c.r, min(c.g, c.b));\n"
                          "    highp float s = d / (v + 1.0e-6);\n"
                          "    highp float h = 0.0;\n"
                          "    if (d > 1.0e-6) {\n"
                          "        if (v == c.r)\n"
                          "            h = (c.g - c.b) / d;\n"
                          "        else if (v == c.g)\n"
                          "            h = 2.0 + (c.b - c.r) / d;\n"
                          "        else\n"
                          "            h = 4.0 + (c.r - c.g) / d;\n"
                          "        if (h < 0.0)\n"
                          "            h += 6.0;\n"
                          "    }\n"
                          "    s = clamp(saturationOffset + s * saturationMultiplier, 0.0, 1.0);\n"
                          "    v = clamp(valueOffset + v * valueMultiplier, 0.0, 1.0);\n"
                          "    highp float i = floor(h);\n"
                          "    highp float f = h - i;\n"
                          "    highp float p = v * (1.0 - s);\n"
                          "    highp float q = v * (1.0 - s * f);\n"
                          "    highp float t = v * (1.0 - s * (1.0 - f));\n"
                          "    highp vec3 rgb;\n"
                          "    if (i < 1.0)\n"
                          "        rgb = vec3(v, t, p);\n"
                          "    else if (i < 2.0)\n"
                          "        rgb = vec3(q, v, p);\n"
                          "    else if (i < 3.0)\n"
                          "        rgb = vec3(p, v, t);\n"
                          "    else if (i < 4.0)\n"
                          "        rgb = vec3(p, q, v);\n"
                          "    else if (i < 5.0)\n"
                          "        rgb = vec3(t, p, v);\n"
                          "    else\n"
                          "        rgb = vec3(v, p, q);\n"
                          "    gl_FragColor = vec4(rgb, c.a);\n"
                          "}\n");
}

bool KeelShaderFilter::hasPosition() const
{
    static const QRegularExpression position(QStringLiteral("\\battribute\\b[^;]*\\bposition\\b"));
    return position.match(m_vertexShader).hasMatch();
}

bool KeelShaderFilter::hasSourceTexture() const
{
    static const QRegularExpression source(QStringLiteral("\\bsourceTexture\\b"));
    return source.match(m_fragmentShader).hasMatch();
}

KeelShaderFilter::Program KeelShaderFilter::program() const
{
    if (m_vertexShader.isEmpty() || m_fragmentShader.isEmpty())
        return NoPass;
    if (!hasPosition() || !hasSourceTexture())
        return Broken;
    const QString vertex = m_vertexShader.simplified();
    const QString fragment = m_fragmentShader.simplified();
    if (vertex != defaultVertexShader().simplified())
        return Unrunnable;
    if (fragment == defaultFragmentShader().simplified())
        return NoPass;
    if (fragment == colourFragmentShader().simplified())
        return Colour;
    return Unrunnable;
}

void KeelShaderFilter::setVertexShader(const QString &source)
{
    if (m_vertexShader == source)
        return;
    m_vertexShader = source;
    emit vertexShaderChanged();
    attributesChanged();
}

void KeelShaderFilter::setFragmentShader(const QString &source)
{
    if (m_fragmentShader == source)
        return;
    m_fragmentShader = source;
    emit fragmentShaderChanged();
    attributesChanged();
}

void KeelShaderFilter::check()
{
    // The spec's two errors; <name>: the object name, else the type's.
    const QString name = objectName().isEmpty() ? QStringLiteral("ShaderFilter") : objectName();
    if (!m_vertexShader.isEmpty() && !hasPosition())
        qWarning("%s vertex shader doesn't specify a \"position\" attribute", qPrintable(name));
    if (!m_fragmentShader.isEmpty() && !hasSourceTexture())
        qWarning("%s fragment shader doesn't specify a \"sourceTexture\" attribute", qPrintable(name));
    // A valid text Keel cannot run: one warning per text pair.
    if (program() == Unrunnable) {
        const QString key = m_vertexShader + QChar(0) + m_fragmentShader;
        if (key != m_warnedFor) {
            m_warnedFor = key;
            qWarning("%s: Keel does not compile shaders at run time and this shader is not one of its built-in "
                     "programs; the pass is skipped",
                     qPrintable(name));
        }
    }
}

void KeelShaderFilter::attributesChanged()
{
    if (!m_complete)
        return;
    check();
    emit filterChanged();
}

void KeelShaderFilter::componentComplete()
{
    m_complete = true;
    // Its own QML properties are uniforms (as Material's): a change re-runs.
    watchExtraProperties(&staticMetaObject);
    check();
}
