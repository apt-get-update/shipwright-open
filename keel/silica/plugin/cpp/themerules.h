// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme's pixel ratio and start drag distance rules, shared by Theme
// (theme.cpp, Keel.SilicaCore) and Sailfish.Silica's plugin
// (silicaplugin.cpp), which sets Qt's start drag distance when the module
// is imported, before Theme exists (it needs Keel.Ambience, not yet
// registered then). Header only: the two are different libraries.
#ifndef KEEL_THEMERULES_H
#define KEEL_THEMERULES_H

#include <cmath>

#include <QByteArray>
#include <QColor>
#include <QList>
#include <QProcessEnvironment>
#include <QScreen>
#include <QString>
#include <QStringList>
#include <QtGlobal>

namespace keel::theme {

// JavaScript's Math.round, as Theme.qml computed these.
inline int jsRound(qreal v)
{
    return static_cast<int>(std::floor(v + 0.5));
}

// Screen.width: the short side, 540 without a screen.
inline int screenWidth(const QScreen *screen)
{
    return screen ? qMin(screen->size().width(), screen->size().height()) : 540;
}

// On a phone without a pixel ratio in the ambience (Keel runs without Qt's
// own high-DPI scaling): the screen width relative to 540 px, in quarter
// steps, at least 1.
inline qreal screenPixelRatio(qreal width)
{
    return qMax(1.0, jsRound(width / 540 * 4) / 4.0);
}

// Theme.startDragDistance: 20 px per unit of pixel ratio (30 on the Jolla
// Phone at 1.5, design/silica-spec/phone-values.adoc).
inline int startDragDistance(qreal pixelRatio)
{
    return jsRound(20 * pixelRatio);
}

// Keel.Ambience's key matching (plugin/src/config.rs, property_for_key):
// a key, without the forwarded dconf directory, letters and digits only,
// lower case, names the pixel ratio as "pixelratio" or "themepixelratio".
inline bool isPixelRatioKey(QString key)
{
    for (const char *dir : { "/desktop/jolla/theme/", "/desktop/sailfish/silica/" }) {
        if (key.startsWith(QLatin1String(dir)))
            key = key.mid(qstrlen(dir));
    }
    QString name;
    for (QChar c : key) {
        if (c.unicode() < 128 && c.isLetterOrNumber())
            name += c.toLower();
    }
    return name == QLatin1String("pixelratio") || name == QLatin1String("themepixelratio");
}

// Keel.Ambience's number parsing (config.rs, parse_number): GVariant text,
// quoted or with a type prefix ("double 1.5"); only a positive ratio counts.
inline qreal parsePixelRatio(const QString &text)
{
    QString t = text.trimmed();
    while (!t.isEmpty() && (t.front() == QLatin1Char('\'') || t.front() == QLatin1Char('"')))
        t.remove(0, 1);
    while (!t.isEmpty() && (t.back() == QLatin1Char('\'') || t.back() == QLatin1Char('"')))
        t.chop(1);
    const QStringList words = t.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    bool ok = false;
    const qreal v = words.isEmpty() ? 0 : words.last().toDouble(&ok);
    return ok && std::isfinite(v) && v > 0 ? v : 0;
}

// keel-shell's environment name for a forwarded dconf key (config.rs,
// env_name_for_forwarded_key).
inline QString forwardedEnvName(const QString &key)
{
    static const struct { const char *dir; const char *prefix; } sources[] = {
        { "/desktop/jolla/theme/", "KEEL_AMBIENCE_" },
        { "/desktop/sailfish/silica/", "KEEL_SILICA_" },
    };
    for (const auto &s : sources) {
        if (!key.startsWith(QLatin1String(s.dir)))
            continue;
        QString out = QLatin1String(s.prefix);
        for (QChar c : key.mid(qstrlen(s.dir)))
            out += c.unicode() < 128 && c.isLetterOrNumber() ? c.toUpper() : QLatin1Char('_');
        return out;
    }
    return QString();
}

// The pixel ratio of Keel.Ambience's explicit override layer
// (KEEL_THEME_PIXEL_RATIO and the other spellings); 0 when unset.
inline qreal overridePixelRatio()
{
    const QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    qreal ratio = 0;
    for (const QString &name : env.keys()) {
        if (name.startsWith(QLatin1String("KEEL_THEME_")) && isPixelRatioKey(name.mid(11))) {
            if (const qreal v = parsePixelRatio(env.value(name)); v > 0)
                ratio = v;
        }
    }
    return ratio;
}

// The pixel ratio of the ambience keel-shell forwarded in the environment
// (KEEL_AMBIENCE_KEYS); 0 when it has none.
inline qreal forwardedPixelRatio()
{
    const QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    qreal ratio = 0;
    const QStringList keys = env.value(QStringLiteral("KEEL_AMBIENCE_KEYS")).split(QLatin1Char(':'), Qt::SkipEmptyParts);
    for (const QString &key : keys) {
        const QString name = forwardedEnvName(key);
        if (!name.isEmpty() && isPixelRatioKey(key) && env.contains(name)) {
            if (const qreal v = parsePixelRatio(env.value(name)); v > 0)
                ratio = v;
        }
    }
    return ratio;
}

// Theme._wallpaperOverlayColor and Palette._wallpaperOverlayColor
// (design/silica-spec/6-background-gpu.adoc, B17 Q10 CORRECTED B18): no
// ambience key; always the scheme default, black at alpha 153 (LightOnDark,
// 0) or white at alpha 90 (DarkOnLight, 1).
inline QColor wallpaperOverlayColor(int colorScheme)
{
    return colorScheme == 1 ? QColor(255, 255, 255, 90) : QColor(0, 0, 0, 153);
}

} // namespace keel::theme

#endif // KEEL_THEMERULES_H
