// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Silica's per-scheme colour defaults that Theme (theme.cpp, Keel.SilicaCore)
// and Palette (private/palette.cpp) both compute in C++
// (design/silica-spec/3-look.adoc, ANSWERED B18). Header only: the two are
// different libraries.
#ifndef KEEL_COLORRULES_H
#define KEEL_COLORRULES_H

#include <QColor>

namespace keel::theme {

// _coverOverlayColor: no ambience key; from the highlight's hue h (Qt's,
// -1 for a grey: an achromatic result). LightOnDark (0) HSV(h, 1.0, 0.4) at
// alpha 0.5; DarkOnLight (1) HSV(h, 0.5, 1.0) at alpha 0.3; as RGB.
inline QColor coverOverlayColor(int colorScheme, const QColor &highlight)
{
    const float hue = highlight.isValid() ? highlight.toHsv().hsvHueF() : -1.0f;
    const bool light = colorScheme == 1;
    return QColor::fromHsvF(hue, light ? 0.5f : 1.0f, light ? 1.0f : 0.4f, light ? 0.3f : 0.5f).toRgb();
}

// backgroundGlowColor without an ambience value: transparent black on a dark
// scheme, the highlight itself (opaque copy) on a light one.
inline QColor backgroundGlowColor(int colorScheme, const QColor &highlight)
{
    if (colorScheme == 1) {
        QColor c = highlight.toRgb();
        c.setAlpha(255);
        return c;
    }
    return QColor(0, 0, 0, 0);
}

} // namespace keel::theme

#endif // KEEL_COLORRULES_H
