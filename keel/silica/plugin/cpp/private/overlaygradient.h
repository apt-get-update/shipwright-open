// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// OverlayGradientBase (Sailfish.Silica.private): the dimmed-edge gradient
// behind Silica's private/OverlayGradient.qml, with Silica's 5 properties:
// startColor, endColor, noise, noiseWeight, direction.
// Clean-room, from the background spec (design/silica-spec/6-background-gpu.adoc,
// section 5): one quad whose corners take startColor or endColor by
// `direction` (the start edge gets startColor), the colour mixed bilinearly
// across it and multiplied by the item's opacity o; the noise texture's red
// channel x noiseWeight is taken off the alpha (never below 0, never added),
// so the dither only breaks banding; output (rgb x o x alpha, alpha): like
// Silica, the opacity counts twice in the colour. startColor and endColor
// start as opaque black. The noise is sampled nearest, repeated, one texel per window pixel
// from the window's centre, y down: it stays fixed to the screen while the
// item moves. Drawn by a scene-graph material (qml/shaders/overlaygradient.*);
// the software scene graph gets the same computation painted into an image
// (render()).
// Like Silica's items it carries Silica's `palette` (Silica's
// OverlayGradient.qml reads palette.overlayBackgroundColor; Qt Quick's own
// Item.palette has no such colour).
#ifndef KEEL_OVERLAYGRADIENT_H
#define KEEL_OVERLAYGRADIENT_H

#include "palette.h"

#include <QColor>
#include <QImage>
#include <QList>
#include <QQuickItem>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

class KeelOverlayGradient : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(OverlayGradientBase)
    Q_PROPERTY(QColor startColor READ startColor WRITE setStartColor NOTIFY startColorChanged)
    Q_PROPERTY(QColor endColor READ endColor WRITE setEndColor NOTIFY endColorChanged)
    Q_PROPERTY(QUrl noise READ noise WRITE setNoise NOTIFY noiseChanged)
    Q_PROPERTY(qreal noiseWeight READ noiseWeight WRITE setNoiseWeight NOTIFY noiseWeightChanged)
    Q_PROPERTY(Direction direction READ direction WRITE setDirection NOTIFY directionChanged)
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    Q_PROPERTY(KeelPalette *palette READ palette CONSTANT OVERRIDE)
#else
    Q_PROPERTY(KeelPalette *palette READ palette CONSTANT)
#endif

public:
    enum Direction { LeftToRight, RightToLeft, TopToBottom, BottomToTop };
    Q_ENUM(Direction)

    explicit KeelOverlayGradient(QQuickItem *parent = nullptr);

    QColor startColor() const { return m_startColor; }
    void setStartColor(const QColor &c) { set(m_startColor, c, &KeelOverlayGradient::startColorChanged); }
    QColor endColor() const { return m_endColor; }
    void setEndColor(const QColor &c) { set(m_endColor, c, &KeelOverlayGradient::endColorChanged); }
    QUrl noise() const { return m_noise; }
    void setNoise(const QUrl &url);
    qreal noiseWeight() const { return m_noiseWeight; }
    void setNoiseWeight(qreal w) { set(m_noiseWeight, w, &KeelOverlayGradient::noiseWeightChanged); }
    Direction direction() const { return m_direction; }
    void setDirection(Direction d) { set(m_direction, d, &KeelOverlayGradient::directionChanged); }
    KeelPalette *palette() const { return m_palette; }

    // The colours of the top-left, top-right, bottom-left and bottom-right
    // corners for the current direction.
    struct Corners {
        QColor topLeft, topRight, bottomLeft, bottomRight;
    };
    Corners cornerColors() const;
    // The gradient as the software scene graph shows it: the shader's computation.
    QImage render() const;

signals:
    void startColorChanged();
    void endColorChanged();
    void noiseChanged();
    void noiseWeightChanged();
    void directionChanged();

protected:
    void componentComplete() override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

private:
    template<typename T>
    void set(T &field, const T &value, void (KeelOverlayGradient::*notify)())
    {
        if (field == value)
            return;
        field = value;
        emit(this->*notify)();
        update();
    }
    void loadNoise();
    qreal devicePixelRatio() const;
    void watchOpacity();
    qreal inheritedOpacity() const;

    KeelPalette *m_palette;
    QColor m_startColor { 0, 0, 0 };  // opaque black, as Silica's
    QColor m_endColor { 0, 0, 0 };
    QUrl m_noise;
    QImage m_noiseImage;
    QString m_noiseFile;  // the decoded noise's file: its texture's key
    bool m_noiseDirty = true;
    qreal m_noiseWeight = 0.1;
    Direction m_direction = TopToBottom;
    QList<QMetaObject::Connection> m_opacityConnections;
    bool m_softwareImage = false;  // the last node was the software image
};

#endif // KEEL_OVERLAYGRADIENT_H
