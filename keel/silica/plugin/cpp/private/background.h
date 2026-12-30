// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Silica's Background module core: Material and the Background item.
// Clean-room, from Keel's Silica spec (design/silica-spec/6-background-gpu.adoc,
// sections 2 "Material" and 3 "Background"; 0-api-reference.adoc) and from
// how Silica's BSD QML uses them (Background/KeyboardBackground.qml,
// Background/CommonKeyboardMaterials.qml).
//
// Names: the Material type is MaterialPrivate here, its name in
// Sailfish.Silica.private (spec section 1; CommonKeyboardMaterials uses it
// because it cannot import the Background module). The item is
// BackgroundBase (Keel's name), on SilicaItemBase (KeyboardBackground reads
// `palette` on it); background/Background.qml names it in
// Sailfish.Silica.Background, as qml/PagedView.qml names PagedViewBase.
//
// Shaders: Silica compiles a material's GLSL at run time. Keel does not link
// Qt's shader compiler (Qt ShaderTools), so a material draws only when its
// (vertexShader, fragmentShader) pair is one of Keel's built-in programs,
// compiled ahead with qsb (qml/shaders/background-*.vert/.frag): the pair is
// matched by the SHA-1 of its whitespace-simplified text. Built-in now:
//   glass       the keyboard's glass material (CommonKeyboardMaterials.qml)
//   color       Keel's: `gl_Position = positionMatrix * position` and
//               `gl_FragColor = color` (texts in background.cpp; also
//               Materials' opaqueColor and translucentColor)
//   default     Material's default pair (Keel's texts, background.cpp): the
//               source (background2D, clipped to its rectangle) with the
//               pattern at 10 % over it; a bare Material draws this
//   glassMaterial  the default vertex stage + GlassMaterial.qml's fragment:
//               the source, `color` over it, the pattern at 10 % over that
//   blur        BlurMaterial.qml's pair: the source, `color` over it
//   monochrome  the default vertex stage + PlatformMaterials.qml's
//               monochrome fragment
// Any other pair logs one warning and draws nothing, as Silica does for a
// shader that fails to compile.
//
// Rules from the spec:
// - Material: the shader texts default to Silica's default pair (not
//   empty; "" still draws nothing); patternSize invalid (-1 x -1) = the
//   pattern texture's size;
//   resetting one of these three restores that default. None of its
//   properties is FINAL: an app may declare its own (silicaitems.h).
//   blending true = premultiplied blending, false = opaque; visible false =
//   nothing drawn. Every extra QML property of the material, and of the
//   Background that uses it, feeds the uniform of the same name (real ->
//   float, color -> premultiplied vec4, matrix4x4 -> mat4, url -> a sampler
//   of that image, linear, repeat, no mipmaps); the material's property wins
//   over the item's of the same name; a change marks the node's material
//   dirty, a shader text change bumps the material's version and rebuilds
//   the program. A sampler without a texture reads opaque black (a GLES
//   unbound texture unit).
// - Background: no material, an empty shader, a size <= 0 or an invisible
//   material: nothing drawn. Defaults radius 0, roundedCorners All,
//   fillMode PreserveAspectWidth. radius / roundedCorners / fillMode ignore
//   an equal value; item properties follow their item's destruction (null,
//   with the change signal).
// - Geometry: r = radius when roundedCorners != 0, else 0 (no clamp). The
//   fill is the item with its four corners chamfered by r (an octagon; the
//   rectangle when r <= 0), the corner node four triangles in the chamfers,
//   with the corner offset (r_c, r_c) at the corner point and (r_c, 0) /
//   (0, r_c) at the edge points, r_c = r for a corner in roundedCorners and
//   0 for the others: every pixel covered once, rounded corners with the
//   1 px edge 1 - smoothstep((r - 0.5)^2, (r + 0.5)^2, d^2), square corners
//   square.
// - Programs (one QSB pair per built-in, three node materials as native's):
//   plain for the fill at an inherited opacity >= 0.999 (Qt's opaque
//   material; blending as Material.blending), opacity for the fill below
//   (always blending), rounded for the corner node (always blending).
// - Matrices: positionMatrix item -> clip; patternMatrix tiles the pattern
//   1:1 in screen pixels from the screen centre, y down, whatever fillMode
//   (pattern size = patternSize when both parts > 0, else the texture's);
//   transformMatrix: the screen frame (0..1 down the screen height, x in
//   the same units, (0.5, 0.5) at the centre), turned into the
//   transformItem's rotation when one is set, then scaled by 1 / aspect for
//   fillMode PreserveAspectWidth on a surface at least as wide as high.
//   fillMode otherwise maps only sourceTexture (sourceMatrix): the
//   sourceItem's texture spread over the screen frame (the window, not the
//   item: a window-sized source shows at each pixel what lies behind it),
//   the clip position scaled by Stretch (1, 1), PreserveAspectWidth
//   (a / t, 1) or PreserveAspectSquare (a, min(t, 1 / t)), a = the window's
//   width / height, t = the texture's (1 without one), into the texture's
//   atlas sub-rectangle; silica_backgroundClip = that sub-rectangle's
//   (centre, half size), and background2D returns transparent outside it.
//   sourceTexture: linear, the provider's wrap (clamp), atlas kept; a
//   dynamic one (ShaderEffectSource, layer) is updated before the frame
//   draws (the node's preprocess()).
//
// The software scene graph runs no shaders: there the built-in programs are
// drawn on the CPU with the same rules (render()), as GlassItem does; it
// cannot read an item's texture, so the source is then an Image's own
// picture (its `source`), as FilteredImage's software path does.
#ifndef KEEL_BACKGROUND_H
#define KEEL_BACKGROUND_H

#include "silicaitems.h"

#include <QImage>
#include <QMatrix4x4>
#include <QMetaProperty>
#include <QPointer>
#include <QQmlParserStatus>
#include <QSizeF>
#include <QString>
#include <QTransform>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

namespace keel::background {
struct Program;
}

class KeelBackgroundMaterial : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_NAMED_ELEMENT(MaterialPrivate)
    Q_PROPERTY(QString vertexShader READ vertexShader WRITE setVertexShader RESET resetVertexShader NOTIFY
                       vertexShaderChanged)
    Q_PROPERTY(QString fragmentShader READ fragmentShader WRITE setFragmentShader RESET resetFragmentShader NOTIFY
                       fragmentShaderChanged)
    Q_PROPERTY(QSizeF patternSize READ patternSize WRITE setPatternSize RESET resetPatternSize NOTIFY
                       patternSizeChanged)
    Q_PROPERTY(bool blending READ blending WRITE setBlending NOTIFY blendingChanged)
    Q_PROPERTY(bool visible READ isVisible WRITE setVisible NOTIFY visibleChanged)

public:
    explicit KeelBackgroundMaterial(QObject *parent = nullptr);

    QString vertexShader() const { return m_vertexShader; }
    void setVertexShader(const QString &source);
    void resetVertexShader();
    QString fragmentShader() const { return m_fragmentShader; }
    void setFragmentShader(const QString &source);
    void resetFragmentShader();
    QSizeF patternSize() const { return m_patternSize; }
    void setPatternSize(const QSizeF &size);
    void resetPatternSize() { setPatternSize(QSizeF()); }
    bool blending() const { return m_blending; }
    void setBlending(bool blending);
    bool isVisible() const { return m_visible; }
    void setVisible(bool visible);

    // Bumped by every shader text change: the program is rebuilt then.
    int version() const { return m_version; }
    // The built-in program of the shader pair, or null (draws nothing).
    const keel::background::Program *program() const { return m_program; }
    bool hasShaders() const { return !m_vertexShader.isEmpty() && !m_fragmentShader.isEmpty(); }

    void classBegin() override {}
    void componentComplete() override;

signals:
    void vertexShaderChanged();
    void fragmentShaderChanged();
    void propertyBindingsChanged();
    void patternSizeChanged();
    void meshResolutionChanged();
    void blendingChanged();
    void visibleChanged();
    void materialChanged();

private slots:
    // Re-reads the shader pair: its program; then materialChanged.
    void updateAttributes();

private:
    QString m_vertexShader;
    QString m_fragmentShader;
    QSizeF m_patternSize;
    bool m_blending = true;
    bool m_visible = true;
    bool m_complete = false;
    int m_version = 0;
    const keel::background::Program *m_program = nullptr;
};

class KeelBackground : public KeelSilicaItemBase
{
    Q_OBJECT
    QML_NAMED_ELEMENT(BackgroundBase)
    Q_PROPERTY(KeelBackgroundMaterial *material READ material WRITE setMaterial NOTIFY materialChanged FINAL)
    Q_PROPERTY(QQuickItem *patternItem READ patternItem WRITE setPatternItem NOTIFY patternItemChanged FINAL)
    Q_PROPERTY(QQuickItem *sourceItem READ sourceItem WRITE setSourceItem NOTIFY sourceItemChanged FINAL)
    Q_PROPERTY(QQuickItem *transformItem READ transformItem WRITE setTransformItem NOTIFY transformItemChanged FINAL)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged FINAL)
    Q_PROPERTY(int roundedCorners READ roundedCorners WRITE setRoundedCorners NOTIFY roundedCornersChanged FINAL)
    Q_PROPERTY(FillMode fillMode READ fillMode WRITE setFillMode NOTIFY fillModeChanged FINAL)

public:
    enum FillMode { Stretch, PreserveAspectWidth, PreserveAspectSquare };
    Q_ENUM(FillMode)
    // Silica's Corners flags (spec section 1), clockwise from the top left.
    enum Corner { NoCorner = 0, TopLeft = 1, TopRight = 2, BottomRight = 4, BottomLeft = 8, AllCorners = 15 };

    explicit KeelBackground(QQuickItem *parent = nullptr);

    KeelBackgroundMaterial *material() const { return m_material; }
    void setMaterial(KeelBackgroundMaterial *material);
    QQuickItem *patternItem() const { return m_patternItem; }
    void setPatternItem(QQuickItem *item);
    QQuickItem *sourceItem() const { return m_sourceItem; }
    void setSourceItem(QQuickItem *item);
    QQuickItem *transformItem() const { return m_transformItem; }
    void setTransformItem(QQuickItem *item);
    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);
    int roundedCorners() const { return m_roundedCorners; }
    void setRoundedCorners(int corners);
    FillMode fillMode() const { return m_fillMode; }
    void setFillMode(FillMode mode);

    // The software scene graph's picture of the item (also the reference the
    // GPU program follows); null when nothing is drawn.
    QImage render() const;

    // For tests: how many updatePaintNode() calls, and how many of them gave
    // the GPU node new vertices or a dirty material.
    Q_INVOKABLE QVariantMap _keelPaintStats() const;

signals:
    void materialChanged();
    void patternItemChanged();
    void sourceItemChanged();
    void transformItemChanged();
    void radiusChanged();
    void roundedCornersChanged();
    void fillModeChanged();

protected:
    void componentComplete() override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private slots:
    void repaint() { update(); }

private:
    bool setItem(QPointer<QQuickItem> &slot, QMetaObject::Connection &watch, QQuickItem *item,
                 void (KeelBackground::*changed)());
    void watchExtraProperties(QObject *object, QList<QMetaObject::Connection> &connections,
                              const QMetaObject *base);
    bool drawable() const;
    // The value for a user uniform: the material's extra property, else the
    // item's; invalid when neither has it.
    QVariant uniformValue(const char *name) const;
    QUrl resolvedUrl(const char *name) const;
    QImage patternImage() const;
    // The software picture's source: the sourceItem Image's own picture.
    QImage sourceImage() const;
    // r: radius when roundedCorners != 0 and radius > 0, else 0.
    qreal effectiveRadius() const;
    // Item coordinates -> pattern texture coordinates and -> the
    // transformMatrix frame (see the header comment), for a pattern of
    // patternSize (empty: unknown).
    QTransform patternFromItem(const QSizeF &patternSize) const;
    QTransform transformFromItem() const;
    // The screen frame of the clip position scaled by (kx, ky), turned into
    // the transform item's axes (frameAxes()), then scaled by `scale`; and
    // 1 / a for PreserveAspectWidth on a surface at least as wide as high.
    QTransform frameFromItem(qreal kx, qreal ky, qreal scale) const;
    void frameAxes(QPointF *ex, QPointF *ey) const;
    qreal aspectWidthScale() const;
    // sourceMatrix: the fill mode's scale on the clip position, the frame,
    // the texture's sub-rectangle; from item coordinates (the software
    // picture) or from the clip position (the GPU programs: screen-fixed).
    QPointF sourceScale(const QSizeF &textureSize) const;
    QTransform sourceFromItem(const QSizeF &textureSize, const QRectF &subRect) const;
    QMatrix4x4 sourceFromClip(const QSizeF &textureSize, const QRectF &subRect) const;
    QSizeF surfaceSize() const;
    // The program's uniform and sampler sources (owner and property, by the
    // program's order: uniforms, then samplers), looked up by name once.
    void resolveSources(const keel::background::Program *program);
    QVariant sourceValue(int index) const;
    QUrl sourceUrl(int index) const;
    // Repaint on opacity changes only for the software picture.
    void watchOpacity(bool software);

    struct UniformSource {
        QPointer<const QObject> owner;
        QMetaProperty property;
    };
    QList<UniformSource> m_sources;
    const KeelBackgroundMaterial *m_sourcesMaterial = nullptr;
    const keel::background::Program *m_sourcesProgram = nullptr;
    int m_sourcesVersion = -1;
    QMetaObject::Connection m_opacityWatch;
    bool m_softwareNode = false;  // the last node was the software image
    int m_paintUpdates = 0;
    int m_geometryUploads = 0;
    int m_materialUploads = 0;

    QPointer<KeelBackgroundMaterial> m_material;
    QPointer<QQuickItem> m_patternItem;
    QPointer<QQuickItem> m_sourceItem;
    QPointer<QQuickItem> m_transformItem;
    QMetaObject::Connection m_materialWatch;
    QMetaObject::Connection m_patternWatch;
    QMetaObject::Connection m_sourceWatch;
    QMetaObject::Connection m_transformWatch;
    QList<QMetaObject::Connection> m_materialSignals;
    QList<QMetaObject::Connection> m_ownProperties;
    qreal m_radius = 0;
    int m_roundedCorners = AllCorners;
    FillMode m_fillMode = PreserveAspectWidth;
    int m_warnedVersion = -1;
    const KeelBackgroundMaterial *m_warnedMaterial = nullptr;
};

#endif // KEEL_BACKGROUND_H
