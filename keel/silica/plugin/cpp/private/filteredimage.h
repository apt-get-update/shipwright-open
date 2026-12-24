// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Silica's FilteredImage and the filter executor. Clean-room, from Keel's
// Silica spec (design/silica-spec/6-background-gpu.adoc, section 4
// "Executor" and "FilteredImage"; 0-api-reference.adoc). The filter types
// are in filters.h.
//
// Name: the item is FilteredImageBase here (Keel's name, as BackgroundBase);
// background/FilteredImage.qml names it in Sailfish.Silica.Background.
//
// Rules from the spec (with agent A's B15 and B17 answers):
// - The filters compile, at plan time, into the list of passes they draw:
//   a Sequence's children in order, a Repeat's body exactly `repetitions`
//   times, each unrolled step planned from the size the previous one
//   produced; the implicit size folds the list once (a Repeat's body once).
//   A disabled filter and an empty sequence compile to nothing. A
//   ShaderFilter adds its pass (output = input size): the colour pass, the
//   magenta fallback for a broken text, nothing for the pass-through or a
//   valid text Keel cannot run (that one warns, filters.cpp).
// - A Convolution / Resize step from input S to target T (m =
//   maximumScaleFactor, 1 for a Convolution): when m > 1 and T is more than
//   m times smaller than S on an axis, intermediates round(T m^k) while
//   still smaller than S on both axes, run from the largest down to T (the
//   same with T / m^k for more than m times larger); else one step S -> T.
//   Each step is a pass pair: along x to (output width, input height), then
//   along y to the step's size. Kernel: the filter's when set, every step,
//   both axes; else the automatic kernel k(r) of each axis's scale ratio
//   r >= 1 on the first step, k(m) on the later ones; a step with S = T and
//   no kernel is skipped.
// - A pass: output at c = w0 sample(c) + sum over pairs j of W_j (sample(c
//   - o_j) + sample(c + o_j)), W_j = w_{2j-1} + w_{2j}, o_j = delta
//   ((2j - 1) w_{2j-1} + 2j w_{2j}) / W_j (a zero-sum pair adds nothing);
//   delta = 1 / the pass pair's input size along the pass's axis; linear
//   sampling, clamp to edge; one full-target quad (a 4-vertex triangle
//   strip), blending off, no scissor. Targets are 8 bits per channel,
//   pooled by size (at most 8 kept, most recently used first); an opaque
//   source gives opaque targets (native: RGB).
// - It runs on the render thread (here: the node's preprocess, before the
//   frame's main pass) only when the source texture changed or a filter,
//   the source or the filtering changed; an item resize only redraws.
//   Debug strings in the category keel.background.filters.
// - A live source (spec 24/12, "FilteredImage over a live item"): before
//   each use of the result a dynamic source texture (a layer, a
//   ShaderEffectSource) is asked to update; the filters run again in that
//   frame when it reports a new picture (or its provider reports a change,
//   or the task is dirty), and on no other frame. The input size of a run
//   is the source texture's size at that moment; the result is the
//   filters' target of it. The node keeps its texture provider and its
//   runs at width or height <= 0 (only the drawn quad goes): a zero-sized,
//   visible FilteredImage is a working texture source.
// - FilteredImage: Qt Quick's image base (source, sourceSize, status,
//   asynchronous, cache, mirror, ... with Image's rules); `filters` applied
//   in order; `sourceItem`'s texture provider, when it is one, replaces the
//   image. `filtering` true runs the filters, false shows the source
//   unfiltered; until written it follows the item's visibility. Implicit
//   size: the source size (the image's pixels, or sourceItem's implicit
//   size rounded: 0 x 0 for a ShaderEffectSource) through the filters'
//   size rule, (-1, -1) without a source; it does not change the filter
//   work. fillMode is Image's
//   (Stretch, PreserveAspectFit, PreserveAspectCrop (may draw outside the
//   item), Tile, TileVertically, TileHorizontally, Pad), the alignments
//   Image's (tiling: they shift the texture origin); the result is sampled
//   linearly, repeat on tiled axes, clamp otherwise; W or H <= 0: nothing.
//   (Keel repeats with geometry: one image node per tile piece on the GPU
//   path, a tiled picture on the software path. QSGImageNode's material
//   ignores the texture's wrap mode.)
//
// Keel's choices:
// - The blur programs (qml/shaders/filter-blur*.frag, written from the
//   spec's words) are 4, by fetch pairs: 1, 2, 3 and up to 8 (native: 8, one
//   per SampleSize); `delta` picks the axis (native transposes and filters
//   along x). Same pixels (spec B17 Q3): unused pair slots are weight 0 at
//   offset 0 (never 0/0), pairs summed centre first, then j ascending.
//   filter-colour.frag and filter-magenta.frag are the ShaderFilter passes.
// - Targets are always RGBA8 (QRhi has no RGB8 render target); for an
//   opaque source the passes write colour only into targets cleared opaque
//   and the result texture reports no alpha channel (spec B17 Q4).
// - Without RHI (the software scene graph, or no rhi/qrhi.h) the same
//   passes run on the CPU, as the GPU would (linear fetches, clamp to edge,
//   8 bits per channel between passes); the tiling modes are composed there
//   too. A sourceItem there is read through its `source` url (an Image).
#ifndef KEEL_FILTEREDIMAGE_H
#define KEEL_FILTEREDIMAGE_H

#include "filters.h"

#include <QImage>
#include <QPointer>
#include <QQuickItem>
#include <QRectF>
#include <QUrl>
#include <QtQml/qqmlregistration.h>
#include <QtQuick/private/qquickimagebase_p.h>

#include <vector>

namespace keel::filters {

// One fetch pair: weight and offset in input texels (both signs).
struct Tap {
    float weight = 0;
    float offset = 0;
};

struct Pass {
    // Blur: the separable convolution below; Colour: the HSV pass;
    // Magenta: native's broken-shader fallback (0.8 magenta + 0.2 input).
    enum Kind { Blur, Colour, Magenta } kind = Blur;
    int axis = 0;      // 0 along x, 1 along y
    QSize inputSize;   // texels
    QSize outputSize;  // texels
    float weight0 = 1; // the centre fetch
    int pairs = 0;     // used entries of taps; unused ones are weight 0, offset 0
    Tap taps[8];
    // Colour: saturationMultiplier, saturationOffset, valueMultiplier, valueOffset.
    float colour[4] = { 1, 0, 1, 0 };
    QString name;      // debug
};

struct Program {
    std::vector<Pass> passes;  // in order, every Repeat round unrolled
    QSize outputSize;
};

// A copy of the filters' values, taken on the GUI side while it waits for
// the scene graph's sync: a run plans its passes from it on the render
// thread, for the source texture's size at that moment. Disabled filters
// and filters that add no pass are left out.
struct FilterStep {
    enum Kind { Resize, Convolution, Loop, Colour, Magenta } kind = Convolution;
    QSize size;                    // Resize: the wanted size
    int fillMode = 0;              // Resize: KeelFill::Mode
    int maximumScaleFactor = 1;    // Resize
    KeelKernel kernel;             // Resize, Convolution
    QString name;                  // Resize: debug
    int repetitions = 1;           // Loop: a Repeat's rounds, 1 for a Sequence
    std::vector<FilterStep> body;  // Loop
    float colour[4] = { 1, 0, 1, 0 };  // Colour: as Pass::colour
};
using FilterPlan = std::vector<FilterStep>;

FilterPlan snapshot(const QList<KeelAbstractFilter *> &filters);
// Compiles the filters for an input of `inputSize`. `fold`: the implicit
// size's single fold (a Repeat's body counts once, spec B17 Q5).
Program compile(const FilterPlan &plan, const QSize &inputSize, bool fold = false);
Program compile(const QList<KeelAbstractFilter *> &filters, const QSize &inputSize, bool fold = false);
// The CPU executor: premultiplied ARGB32 in; out premultiplied ARGB32, or
// RGB32 when `opaque` (alpha kept 1 in every pass, spec B17 Q4).
QImage runOnCpu(const QImage &source, const std::vector<Pass> &passes, bool opaque);

} // namespace keel::filters

class KeelFilteredImage : public QQuickImageBase
{
    Q_OBJECT
    QML_NAMED_ELEMENT(FilteredImageBase)
    Q_PROPERTY(bool filtering READ filtering WRITE setFiltering NOTIFY filteringChanged FINAL)
    Q_PROPERTY(QQmlListProperty<KeelAbstractFilter> filters READ filters NOTIFY filtersChanged FINAL)
    Q_PROPERTY(QQuickItem *sourceItem READ sourceItem WRITE setSourceItem NOTIFY sourceItemChanged FINAL)
    Q_PROPERTY(FillMode fillMode READ fillMode WRITE setFillMode NOTIFY fillModeChanged FINAL)
    Q_PROPERTY(HAlignment horizontalAlignment READ horizontalAlignment WRITE setHorizontalAlignment NOTIFY
                       horizontalAlignmentChanged FINAL)
    Q_PROPERTY(VAlignment verticalAlignment READ verticalAlignment WRITE setVerticalAlignment NOTIFY
                       verticalAlignmentChanged FINAL)
    Q_CLASSINFO("DefaultProperty", "filters")

public:
    // Qt Quick Image's enums (names and values).
    enum FillMode { Stretch, PreserveAspectFit, PreserveAspectCrop, Tile, TileVertically, TileHorizontally, Pad };
    Q_ENUM(FillMode)
    enum HAlignment { AlignLeft = Qt::AlignLeft, AlignRight = Qt::AlignRight, AlignHCenter = Qt::AlignHCenter };
    Q_ENUM(HAlignment)
    enum VAlignment { AlignTop = Qt::AlignTop, AlignBottom = Qt::AlignBottom, AlignVCenter = Qt::AlignVCenter };
    Q_ENUM(VAlignment)

    explicit KeelFilteredImage(QQuickItem *parent = nullptr);
    ~KeelFilteredImage() override;

    bool filtering() const { return m_filtering; }
    void setFiltering(bool filtering);
    QQmlListProperty<KeelAbstractFilter> filters();
    QQuickItem *sourceItem() const { return m_sourceItem; }
    void setSourceItem(QQuickItem *item);
    FillMode fillMode() const { return m_fillMode; }
    void setFillMode(FillMode mode);
    HAlignment horizontalAlignment() const { return m_horizontalAlignment; }
    void setHorizontalAlignment(HAlignment alignment);
    VAlignment verticalAlignment() const { return m_verticalAlignment; }
    void setVerticalAlignment(VAlignment alignment);

    bool isTextureProvider() const override { return true; }
    QSGTextureProvider *textureProvider() const override;

public slots:
    // Drops every GPU resource (the window's scene graph is invalidated).
    void invalidateSceneGraph();

signals:
    void filteringChanged();
    void filtersChanged();
    void sourceItemChanged();
    void fillModeChanged();
    void horizontalAlignmentChanged();
    void verticalAlignmentChanged();

protected:
    void pixmapChange() override;
    void updatePolish() override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void releaseResources() override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private slots:
    // A filter, the source or `filtering` changed: re-run.
    void contentChanged();
    // The source item's provider reports a texture (queued to here).
    void sourceTextureChanged();

private:
    static void appendFilter(QQmlListProperty<KeelAbstractFilter> *list, KeelAbstractFilter *filter);
    static qsizetype filterCount(QQmlListProperty<KeelAbstractFilter> *list);
    static KeelAbstractFilter *filterAt(QQmlListProperty<KeelAbstractFilter> *list, qsizetype index);
    static void clearFilters(QQmlListProperty<KeelAbstractFilter> *list);

    void applyFiltering(bool filtering);
    // The source size (invalid without a source) and the result's.
    QSize sourceSize() const;
    QSize outputSize() const;

    bool m_filtering = true;
    bool m_filteringWritten = false;
    QList<KeelAbstractFilter *> m_filters;
    QPointer<QQuickItem> m_sourceItem;
    QList<QMetaObject::Connection> m_sourceWatch;
    FillMode m_fillMode = Stretch;
    HAlignment m_horizontalAlignment = AlignHCenter;
    VAlignment m_verticalAlignment = AlignVCenter;

    QImage m_image;          // the loaded source (premultiplied)
    int m_imageVersion = 0;  // bumped per loaded image
    int m_contentVersion = 0;  // bumped by any change of the result
    int m_cpuVersion = -1;   // the software path's last run
    bool m_hasNode = false;  // written at sync (the GUI thread waits)
    mutable class KeelFilteredImageProvider *m_provider = nullptr;
};

#endif // KEEL_FILTEREDIMAGE_H
