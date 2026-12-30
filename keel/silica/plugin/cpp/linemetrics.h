// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Qt 5's line height and baseline for every text in a font family.
//
// Qt 5 took a font's ascent and descent from FreeType, which rounds each of
// them up to a whole pixel. Qt 6 reads them from the font's tables with their
// fraction and rounds up only the sum: with Sail Sans Pro Light at 30 px a
// line is 38 px instead of 39 and the baseline is at 29.5 instead of 30, and
// a page of text drifts by a pixel per line.
//
// Qt 6 still takes FreeType's values for a font that has embedded bitmaps
// (it looks for one of their tables: EBLC, CBLC or bdat). So the family's
// font is registered again as an application font, in memory only, with an
// empty `bdat` table added: FreeType, HarfBuzz and fontconfig do not read
// that table, the glyphs stay the same, and an application font replaces the
// system font of the same name in Qt's database. Every text in the process
// then has Qt 5's metrics, plain Text and FontMetrics included, at no cost
// per item. Web pages are not touched: Qt WebEngine opens font files itself
// and skips a font that has no file.
//
// Not done for (they keep Qt 6's metrics): a font with embedded bitmaps
// (it has them already), a variable font (its instances share one file) and
// a font of more than 4 MB. A fallback font (emoji, CJK) is not part of the
// family either.
#ifndef KEEL_LINEMETRICS_H
#define KEEL_LINEMETRICS_H

#include <QString>

namespace keel {

// Once per family and process; the regular and the bold face. Main thread.
void useWholeLineMetrics(const QString &family);

} // namespace keel

#endif // KEEL_LINEMETRICS_H
