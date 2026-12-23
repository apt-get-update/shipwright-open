// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// RoundedWindowCorners (Sailfish.Silica.private): cuts the corners of the
// window round, so the wallpaper or the compositor shows through where the
// screen's corners are round. Clean-room from
// design/silica-spec/6-background-gpu.adoc, section 7: properties `radius`
// (real) and `corners` (Corner flags: None 0, TopLeft 1, TopRight 2,
// BottomRight 4, BottomLeft 8, All 15, clockwise from the top left);
// signals radiusChanged, cornersChanged; the private method
// invalidateSceneGraph().
//
// The spec's rules:
//   * nothing is drawn when `corners` is None;
//   * each selected corner gets a patch whose corner coordinate is the pixel
//     offset from that corner's arc centre, (radius, radius) in from the
//     corner;
//   * coverage = smoothstep over the squared offset between (radius - 0.5)^2
//     and (radius + 0.5)^2: 0 inside the arc, 1 outside, a 1 px soft edge;
//   * blend: destination x (1 - coverage), colour and alpha alike (source
//     factor zero, destination factor one minus source alpha): outside the
//     arc the window becomes transparent black.
// Native Silica draws this with its own GL program after the scene. Keel
// draws it as the last node of the scene graph instead (a QSGMaterial with
// that blend, qml/shaders/roundedwindowcorners.vert/.frag): the item covers
// the window and is stacked above everything else (ApplicationWindow puts it
// there). Each patch is the radius x radius square at its corner (two
// triangles; the native one triangle covers the same pixels that matter).
// radius is in item units, the 1 px edge in device pixels (both scaled by the
// window's device pixel ratio). A radius of 0 or less draws nothing either.
// The software scene graph gets the same coverage painted with
// QPainter::CompositionMode_DestinationOut (a render node).
// Defaults radius 0, corners All, as Silica's constructor (the radius 0
// draws nothing until it is set). The setters ignore an equal value, else
// store, update() and then emit the change signal.
#ifndef KEEL_ROUNDEDWINDOWCORNERS_H
#define KEEL_ROUNDEDWINDOWCORNERS_H

#include <QImage>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelRoundedWindowCorners : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(RoundedWindowCorners)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)
    Q_PROPERTY(Corners corners READ corners WRITE setCorners NOTIFY cornersChanged)

public:
    enum Corner {
        None = 0,
        TopLeft = 1,
        TopRight = 2,
        BottomRight = 4,
        BottomLeft = 8,
        All = TopLeft | TopRight | BottomRight | BottomLeft
    };
    Q_DECLARE_FLAGS(Corners, Corner)
    Q_FLAG(Corners)

    explicit KeelRoundedWindowCorners(QQuickItem *parent = nullptr);

    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);
    Corners corners() const { return m_corners; }
    void setCorners(Corners corners);

    // The spec's coverage for a squared offset from the arc centre, both in
    // device pixels: 0 inside the arc, 1 outside.
    static qreal coverage(qreal radius, qreal squaredOffset);
    // The coverage of one corner patch as alpha (premultiplied black), side
    // ceil(radius x dpr) device pixels, oriented as the top-left corner.
    static QImage coverageImage(qreal radius, qreal dpr);

signals:
    void radiusChanged();
    void cornersChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private Q_SLOTS:
    // The scene graph went away (its window's GL context or RHI): the next
    // frame builds a new node.
    void invalidateSceneGraph();

private:
    bool drawsNothing() const;
    qreal devicePixelRatio() const;

    qreal m_radius = 0;
    Corners m_corners = All;
    bool m_resetNode = false;
    QMetaObject::Connection m_invalidatedConnection;  // to the current window's sceneGraphInvalidated
};

Q_DECLARE_OPERATORS_FOR_FLAGS(KeelRoundedWindowCorners::Corners)

#endif // KEEL_ROUNDEDWINDOWCORNERS_H
