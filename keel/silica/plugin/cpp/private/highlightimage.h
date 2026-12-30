// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// SilicaHighlightImage (Sailfish.Silica.private, Keel's name): the native
// base of qml/private/HighlightImageBase.qml, Silica's HighlightImageBase.
// Clean-room, from the look spec (design/silica-spec/3-look.adoc,
// "Silica::HighlightImageBase") and the API reference:
//
//   - an image (Qt Quick's Image: sources, fill modes, alignments) with the
//     SilicaItem `highlighted` and `palette` (silicaitems.h);
//   - color (QColor, transparent and not set until assigned; assigning, even
//     the same value, marks it set; reset clears the mark), highlightColor
//     (white until bound), colorWeight 0.4, monochromeWeight 1.0, each
//     equality-checked, repainting, then notifying;
//   - drawn tinted while highlighted or once color is set, in highlightColor
//     while highlighted, else in color; otherwise as a plain Image.
//
// None of these is FINAL: an app may declare its own (silicaitems.h).
//
// The tint, per pixel (p the premultiplied texel, a its alpha): the mean m
// over r, g, b of |2 p - a| / max(a, 1/255) (0 for mid-grey, 1 for black,
// white or a full primary), the weight w = colorWeight (1 - m) +
// monochromeWeight m, and the output (1 - w) p + w T a, T the tint's
// straight RGBA, times the opacity. Drawn by a scene-graph material
// (qml/shaders/highlightimage.*) over the Image's own geometry; the software
// scene graph (and an antialiased Image, whose geometry the material does not
// take) shows the same computation done on the image (tinted()).
#ifndef KEEL_HIGHLIGHTIMAGE_H
#define KEEL_HIGHLIGHTIMAGE_H

#include "silicaitems.h"

#include <QtQuick/private/qquickimage_p.h>

#include <QColor>
#include <QImage>
#include <QtQml/qqmlregistration.h>

class KeelHighlightImage : public QQuickImage
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SilicaHighlightImage)
    Q_PROPERTY(bool __keel_silica_style READ silicaStyle CONSTANT FINAL)
    Q_PROPERTY(bool highlighted READ highlighted WRITE setHighlighted RESET resetHighlighted
                       NOTIFY highlightedChanged)
    // Shadows QQuickItem::palette (Qt 6). Qt 6.10+ warns about a shadowing
    // property unless it is marked OVERRIDE, which older moc does not know.
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    Q_PROPERTY(KeelPalette *palette READ palette CONSTANT OVERRIDE)
#else
    Q_PROPERTY(KeelPalette *palette READ palette CONSTANT)
#endif
    Q_PROPERTY(QColor color READ color WRITE setColor RESET resetColor NOTIFY colorChanged)
    Q_PROPERTY(QColor highlightColor READ highlightColor WRITE setHighlightColor NOTIFY highlightColorChanged)
    Q_PROPERTY(qreal colorWeight READ colorWeight WRITE setColorWeight NOTIFY colorWeightChanged)
    Q_PROPERTY(qreal monochromeWeight READ monochromeWeight WRITE setMonochromeWeight
                       NOTIFY monochromeWeightChanged)
    // Keel's: whether the tint is drawn (highlighted, or color set).
    Q_PROPERTY(bool _keelTinted READ isTinted NOTIFY tintedChanged FINAL)

public:
    explicit KeelHighlightImage(QQuickItem *parent = nullptr);

    bool silicaStyle() const { return true; }
    bool highlighted() const { return m_style.highlighted(); }
    void setHighlighted(bool highlighted);
    void resetHighlighted();
    KeelPalette *palette() const { return m_style.palette(); }

    QColor color() const { return m_color; }
    void setColor(const QColor &color);
    void resetColor();
    QColor highlightColor() const { return m_highlightColor; }
    void setHighlightColor(const QColor &color);
    qreal colorWeight() const { return m_colorWeight; }
    void setColorWeight(qreal weight);
    qreal monochromeWeight() const { return m_monochromeWeight; }
    void setMonochromeWeight(qreal weight);

    bool isTinted() const { return highlighted() || m_colorSet; }
    QColor tintColor() const { return highlighted() ? m_highlightColor : m_color; }

    // The tint applied to a whole image, as the software scene graph shows it
    // (premultiplied ARGB32).
    static QImage tinted(const QImage &image, const QColor &tint, qreal colorWeight, qreal monochromeWeight);

signals:
    void highlightedChanged();
    void colorChanged();
    void highlightColorChanged();
    void colorWeightChanged();
    void monochromeWeightChanged();
    void tintedChanged();

protected:
    void classBegin() override;
    void componentComplete() override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *data) override;

private:
    void changeTint(bool wasTinted);

    KeelSilicaStyle m_style { this };
    QColor m_color { Qt::transparent };
    bool m_colorSet = false;
    QColor m_highlightColor { Qt::white };
    qreal m_colorWeight = 0.4;
    qreal m_monochromeWeight = 1.0;
};

#endif // KEEL_HIGHLIGHTIMAGE_H
