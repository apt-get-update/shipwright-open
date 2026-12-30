// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Silica's Background filters: the Kernel value type and its QML helpers
// (KernelPrivate), the filter types (AbstractFilter, ConvolutionFilter,
// ResizeFilter, SequenceFilter, RepeatFilter, ShaderFilter) and Fill.
// Clean-room, from Keel's Silica spec (design/silica-spec/6-background-gpu.adoc,
// sections 1 and 4; 0-api-reference.adoc). The executor that runs them and
// the FilteredImage item are in filteredimage.h.
//
// Names: the spec's section 1 has the filter classes creatable only in
// Sailfish.Silica.private, as ConvolutionFilterPrivate, ResizeFilterPrivate,
// SequenceFilterPrivate, RepeatFilterPrivate, ShaderFilterPrivate, with
// FillPrivate and the KernelPrivate singleton. Kernel is a value type; Qt 6
// gives value types lowercase names, so it is `kernel` here.
//
// Rules from the spec (with agent A's B15 answers):
// - Kernel: up to 17 weights, weight i the texel at offset +-i (i = 0 the
//   centre); weight count per SampleSize (5, 9, ..., 33 texels) =
//   (samples + 1) / 2 = 3, 5, ..., 17. gaussian(size, deviation): n = the
//   size's count (size < 1 -> 3, >= 8 -> 17), deviation 0 -> (n + 1) * 0.6,
//   r_i = exp(-i^2 / (2 deviation^2)), normalised so r_0 + 2 sum r_i = 1
//   (the 1 / (deviation sqrt(2 pi)) factor cancels). fromWeights(array): up
//   to 17 values as given (no normalisation), zero-padded, always weight
//   count 17 and SampleSize33. A null kernel: count 0, sampleSize 0.
// - The automatic kernel (a ResizeFilter without a kernel): k(s) =
//   gaussian(the first size of SampleSize5 ... SampleSize29 whose count >=
//   trunc(s / 0.6) - 1, else SampleSize33; s).
// - AbstractFilter: `enabled` (default true; a disabled filter adds no
//   pass). Every setter ignores an equal value, else stores, emits its own
//   change signal, then filterChanged (up to the FilteredImage).
// - ConvolutionFilter: `kernel`, default null (resettable): null = no pass;
//   else one horizontal then one vertical pass at the input size.
// - ResizeFilter (a ConvolutionFilter): size (default -1 x -1: invalid, then
//   the output is the input size and it acts as a ConvolutionFilter),
//   fillMode (Fill.Mode, default Stretch: `size`; Fit / ByExpanding: the
//   input scaled into `size` keeping the aspect, QSize::scaled's rule),
//   maximumScaleFactor (default 8; <= 1: no multi-pass split). Resetting
//   `size` is allowed and does nothing: the size stays.
// - None of the filters' properties is FINAL: an app may declare its own
//   (silicaitems.h).
// - SequenceFilter: its enabled children in order; RepeatFilter (a
//   SequenceFilter): exactly `repetitions` (default 1, clamped to >= 1)
//   rounds, each round's output feeding the next (spec B17 Q5).
// - Kernel is a value type compared by value: writing an equal kernel
//   emits nothing and re-runs nothing (spec B17 Q1).
// - ShaderFilter: vertexShader / fragmentShader default to a pass-through
//   (attributes `position`, a clip-space vec4, and `textureCoord`, a vec2;
//   the varying `sourceCoord`; the fragment samples `sourceTexture` there),
//   reset restores them; either text empty: no pass; output = input size.
//   The vertex code must declare attribute `position`, the fragment code
//   must read `sourceTexture`, else the spec's error and native's fallback
//   pass: 0.8 opaque magenta + 0.2 the input sample. Its other QML
//   properties are uniforms. Keel does not compile shaders at run time (as
//   MaterialPrivate, background.h; spec B17 Q2): its built-in programs are
//   the pass-through (no pass needed) and the wallpaper colour pass (HSV:
//   S' = clamp(saturationOffset + S saturationMultiplier), V' =
//   clamp(valueOffset + V valueMultiplier), alpha kept); any other valid
//   pair is skipped (the input passes through) with one warning.
//
// Keel's choices: Kernel's `weights` (the weightCount values) is Keel's
// read-only view; `filters` is the default property of SequenceFilter (and
// FilteredImage).
#ifndef KEEL_FILTERS_H
#define KEEL_FILTERS_H

#include <QJSValue>
#include <QList>
#include <QObject>
#include <QQmlListProperty>
#include <QQmlParserStatus>
#include <QSharedData>
#include <QSize>
#include <QString>
#include <QtQml/qqmlregistration.h>

#include <array>

// Fill.Mode (spec section 1): Stretch 0, PreserveAspectFit 1,
// PreserveAspectByExpanding 2; Sailfish.Silica.Background's Fill.qml has
// the same values.
namespace KeelFill {
Q_NAMESPACE
QML_NAMED_ELEMENT(FillPrivate)
enum Mode { Stretch = 0, PreserveAspectFit = 1, PreserveAspectByExpanding = 2 };
Q_ENUM_NS(Mode)
} // namespace KeelFill

class KeelKernelData;

class KeelKernel
{
    Q_GADGET
    QML_VALUE_TYPE(kernel)
    Q_PROPERTY(QList<qreal> weights READ weightList FINAL)
    Q_PROPERTY(int weightCount READ weightCount FINAL)
    Q_PROPERTY(int sampleSize READ sampleSize FINAL)

public:
    static constexpr int MaximumWeights = 17;

    KeelKernel();
    KeelKernel(const KeelKernel &other);
    KeelKernel &operator=(const KeelKernel &other);
    ~KeelKernel();

    // At most MaximumWeights, the rest zero; count 17, SampleSize33.
    static KeelKernel fromWeights(const float *weights, int count);
    // sampleSize: a KernelPrivate::SampleSize (clamped).
    static KeelKernel gaussian(int sampleSize, qreal deviation);
    // The executor's automatic kernel for a scale ratio / deviation.
    static KeelKernel automatic(qreal deviation);

    bool isNull() const { return weightCount() == 0; }
    int weightCount() const;
    int sampleSize() const;
    float weight(int i) const;  // 0 beyond the count
    QList<qreal> weightList() const;

    Q_INVOKABLE QString toString() const;

    friend bool operator==(const KeelKernel &a, const KeelKernel &b);
    friend bool operator!=(const KeelKernel &a, const KeelKernel &b) { return !(a == b); }

private:
    QSharedDataPointer<KeelKernelData> d;
};

// The QML helpers of Kernel (spec: Silica::Private::QmlKernel).
class KeelKernelPrivate : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(KernelPrivate)
    QML_SINGLETON

public:
    enum SampleSize {
        SampleSize5,
        SampleSize9,
        SampleSize13,
        SampleSize17,
        SampleSize21,
        SampleSize25,
        SampleSize29,
        SampleSize33,
    };
    Q_ENUM(SampleSize)

    explicit KeelKernelPrivate(QObject *parent = nullptr);

    // 3, 5, ..., 17 (the spec's table); 0 for a value out of the enum.
    Q_INVOKABLE static int weightCountForSampleSize(int size);
    // The first of SampleSize5 ... SampleSize29 whose weight count >=
    // trunc(deviation / 0.6) - 1, else SampleSize33 (not a QML method).
    static int sampleSizeForDeviation(qreal deviation);
    Q_INVOKABLE static KeelKernel gaussian(int sampleSize, qreal deviation);
    Q_INVOKABLE static KeelKernel gaussian(int sampleSize);
    Q_INVOKABLE static KeelKernel fromWeights(const QJSValue &weights);
};

class KeelAbstractFilter : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ANONYMOUS
    Q_PROPERTY(bool enabled READ isEnabled WRITE setEnabled NOTIFY enabledChanged)

public:
    explicit KeelAbstractFilter(QObject *parent = nullptr);

    bool isEnabled() const { return m_enabled; }
    void setEnabled(bool enabled);

    void classBegin() override {}
    void componentComplete() override;

signals:
    void enabledChanged();
    void filterChanged();

protected:
    // Extra (QML-declared) properties beyond `base` emit filterChanged.
    void watchExtraProperties(const QMetaObject *base);

private:
    bool m_enabled = true;
};

class KeelConvolutionFilter : public KeelAbstractFilter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ConvolutionFilterPrivate)
    Q_PROPERTY(KeelKernel kernel READ kernel WRITE setKernel RESET resetKernel NOTIFY kernelChanged)

public:
    explicit KeelConvolutionFilter(QObject *parent = nullptr);

    KeelKernel kernel() const { return m_kernel; }
    void setKernel(const KeelKernel &kernel);
    void resetKernel() { setKernel(KeelKernel()); }

signals:
    void kernelChanged();

private:
    KeelKernel m_kernel;
};

class KeelResizeFilter : public KeelConvolutionFilter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ResizeFilterPrivate)
    Q_PROPERTY(QSize size READ size WRITE setSize RESET resetSize NOTIFY sizeChanged)
    Q_PROPERTY(int fillMode READ fillMode WRITE setFillMode NOTIFY fillModeChanged)
    Q_PROPERTY(int maximumScaleFactor READ maximumScaleFactor WRITE setMaximumScaleFactor NOTIFY
                       maximumScaleFactorChanged)

public:
    explicit KeelResizeFilter(QObject *parent = nullptr);

    QSize size() const { return m_size; }
    void setSize(const QSize &size);
    void resetSize() {}
    int fillMode() const { return m_fillMode; }
    void setFillMode(int mode);
    int maximumScaleFactor() const { return m_maximumScaleFactor; }
    void setMaximumScaleFactor(int factor);

    // The spec's debug names (ResizePreseveAspectExpanding: native's typo).
    QString debugName() const;

signals:
    void sizeChanged();
    void fillModeChanged();
    void maximumScaleFactorChanged();

private:
    QSize m_size { -1, -1 };
    int m_fillMode = KeelFill::Stretch;
    int m_maximumScaleFactor = 8;
};

class KeelSequenceFilter : public KeelAbstractFilter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SequenceFilterPrivate)
    Q_PROPERTY(QQmlListProperty<KeelAbstractFilter> filters READ filters NOTIFY filtersChanged)
    Q_CLASSINFO("DefaultProperty", "filters")

public:
    explicit KeelSequenceFilter(QObject *parent = nullptr);

    QQmlListProperty<KeelAbstractFilter> filters();
    const QList<KeelAbstractFilter *> &filterList() const { return m_filters; }

signals:
    void filtersChanged();

private:
    static void appendFilter(QQmlListProperty<KeelAbstractFilter> *list, KeelAbstractFilter *filter);
    static qsizetype filterCount(QQmlListProperty<KeelAbstractFilter> *list);
    static KeelAbstractFilter *filterAt(QQmlListProperty<KeelAbstractFilter> *list, qsizetype index);
    static void clearFilters(QQmlListProperty<KeelAbstractFilter> *list);

    QList<KeelAbstractFilter *> m_filters;
};

class KeelRepeatFilter : public KeelSequenceFilter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(RepeatFilterPrivate)
    Q_PROPERTY(int repetitions READ repetitions WRITE setRepetitions NOTIFY repetitionsChanged)

public:
    explicit KeelRepeatFilter(QObject *parent = nullptr);

    int repetitions() const { return m_repetitions; }
    void setRepetitions(int repetitions);

signals:
    void repetitionsChanged();

private:
    int m_repetitions = 1;
};

class KeelShaderFilter : public KeelAbstractFilter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ShaderFilterPrivate)
    Q_PROPERTY(QString vertexShader READ vertexShader WRITE setVertexShader RESET resetVertexShader NOTIFY
                       vertexShaderChanged)
    Q_PROPERTY(QString fragmentShader READ fragmentShader WRITE setFragmentShader RESET resetFragmentShader NOTIFY
                       fragmentShaderChanged)

public:
    explicit KeelShaderFilter(QObject *parent = nullptr);

    QString vertexShader() const { return m_vertexShader; }
    void setVertexShader(const QString &source);
    void resetVertexShader() { setVertexShader(defaultVertexShader()); }
    QString fragmentShader() const { return m_fragmentShader; }
    void setFragmentShader(const QString &source);
    void resetFragmentShader() { setFragmentShader(defaultFragmentShader()); }

    // Keel's pass-through texts (the defaults).
    static QString defaultVertexShader();
    static QString defaultFragmentShader();
    // The wallpaper blur's colour pass (background/GlassBlur.qml carries
    // the same text; keep the two in step): Keel's built-in program.
    static QString colourFragmentShader();

    // What the executor does with this filter's shader pair.
    enum Program {
        NoPass,      // either text empty, or the default pass-through
        Colour,      // the built-in colour pass (default vertex + colour text)
        Broken,      // no `position` / no `sourceTexture`: native's fallback,
                     // 0.8 opaque magenta + 0.2 the input
        Unrunnable,  // a valid text Keel cannot compile: skipped (the input
                     // passes through), one warning
    };
    Program program() const;

    // Re-checks the shaders (the spec's position / sourceTexture errors)
    // and re-runs the image's filters.
    Q_INVOKABLE void attributesChanged();

    void componentComplete() override;

signals:
    void vertexShaderChanged();
    void fragmentShaderChanged();

private:
    void check();
    bool hasPosition() const;
    bool hasSourceTexture() const;

    QString m_vertexShader;
    QString m_fragmentShader;
    bool m_complete = false;
    QString m_warnedFor;  // the text pair the "cannot run" warning was for
};

#endif // KEEL_FILTERS_H
