// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// See linemetrics.h.

#include "linemetrics.h"

#include <QByteArray>
#include <QDataStream>
#include <QFont>
#include <QFontDatabase>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QIODevice>
#include <QList>
#include <QMap>
#include <QRawFont>
#include <QSet>
#include <QtEndian>
#include <QtMath>

namespace {

constexpr qsizetype kMaxFontSize = 4 * 1024 * 1024;

// The tables Qt, FreeType and HarfBuzz use (QRawFont has no list of a font's
// tables, only a look-up by name).
const char *const kTables[] = {
    "BASE", "CFF ", "CFF2", "COLR", "CPAL", "GDEF", "GPOS", "GSUB", "JSTF", "MATH", "OS/2",
    "VORG", "ankr", "bsln", "cmap", "cvt ", "feat", "fpgm", "gasp", "glyf", "head", "hhea",
    "hmtx", "just", "kern", "kerx", "lcar", "loca", "ltag", "maxp", "meta", "morx", "mort",
    "name", "opbd", "post", "prep", "prop", "trak", "vhea", "vmtx"
};
// A font with one of these is left as it is (linemetrics.h).
const char *const kLeaveAlone[] = { "fvar", "EBLC", "CBLC", "bloc", "bdat", "sbix", "SVG " };

quint32 checksum(const QByteArray &padded)
{
    quint32 sum = 0;
    for (qsizetype i = 0; i + 4 <= padded.size(); i += 4)
        sum += qFromBigEndian<quint32>(padded.constData() + i);
    return sum;
}

// The font file of `raw` with an empty bdat table, or nothing.
QByteArray withBitmapTable(const QRawFont &raw)
{
    for (const char *tag : kLeaveAlone) {
        if (!raw.fontTable(tag).isEmpty())
            return {};
    }
    QMap<QByteArray, QByteArray> tables; // sorted by tag, as the file must be
    qsizetype size = 0;
    for (const char *tag : kTables) {
        const QByteArray table = raw.fontTable(tag);
        size += table.size();
        if (size > kMaxFontSize)
            return {};
        if (!table.isEmpty())
            tables.insert(QByteArray(tag), table);
    }
    if (tables.value("head").size() < 54 || tables.value("hhea").size() < 36)
        return {};
    tables.insert("bdat", QByteArray(4, '\0'));

    // Qt 6 steps from line to line in a QTextDocument (TextEdit, rich text)
    // by FreeType's height, the sum rounded to the nearest pixel, where it
    // rounded up before: a line gap of 0.008 em makes that round up too at
    // text sizes, so that no text loses a pixel. (KeelDocumentLines,
    // private/documentlines.h, gives Silica's own texts the exact height.)
    const auto unitsPerEm = qFromBigEndian<quint16>(tables.value("head").constData() + 18);
    QByteArray &hhea = tables["hhea"];
    const auto gap = qFromBigEndian<qint16>(hhea.constData() + 8);
    qToBigEndian<qint16>(qMax<int>(gap, unitsPerEm * 8 / 1000), hhea.data() + 8);

    const int count = int(tables.size());
    int log2 = 0;
    while ((2 << log2) <= count)
        ++log2;
    const int range = 16 << log2;
    const bool cff = tables.contains("CFF ") || tables.contains("CFF2");

    QByteArray directory;
    QByteArray body;
    body.reserve(size + 4 * count);
    QDataStream out(&directory, QIODevice::WriteOnly); // big endian, as the file
    out << quint32(cff ? 0x4F54544F : 0x00010000) << quint16(count) << quint16(range) << quint16(log2)
        << quint16(16 * count - range);
    for (auto it = tables.cbegin(); it != tables.cend(); ++it) {
        QByteArray padded = it.value();
        padded.append((4 - padded.size() % 4) % 4, '\0');
        out.writeRawData(it.key().constData(), 4);
        out << checksum(padded) << quint32(12 + 16 * count + body.size()) << quint32(it.value().size());
        body += padded;
    }
    return directory + body;
}

} // namespace

void keel::useWholeLineMetrics(const QString &family)
{
    static QSet<QString> done;
    if (family.isEmpty() || done.contains(family) || !qobject_cast<QGuiApplication *>(QCoreApplication::instance()))
        return;
    done.insert(family);

    QFont font(family);
    font.setPixelSize(31);
    // Both are read before one is registered: that replaces the font Qt finds.
    QList<QByteArray> files;
    QSet<QByteArray> heads; // the same face again: bold made from the regular
    for (const bool bold : { false, true }) {
        font.setBold(bold);
        const QRawFont raw = QRawFont::fromFont(font);
        const QByteArray head = raw.isValid() ? raw.fontTable("head") : QByteArray();
        if (head.isEmpty() || heads.contains(head))
            continue;
        heads.insert(head);
        const QByteArray file = withBitmapTable(raw);
        if (!file.isEmpty())
            files.append(file);
    }
    QList<int> ids;
    for (const QByteArray &file : std::as_const(files)) {
        const int id = QFontDatabase::addApplicationFontFromData(file);
        if (id >= 0)
            ids.append(id);
    }
    // A Qt that no longer looks at the table: nothing gained, so drop the copies.
    font.setBold(false);
    const QFontMetricsF metrics(font);
    if (!ids.isEmpty() && (metrics.ascent() != qCeil(metrics.ascent()) || metrics.descent() != qCeil(metrics.descent()))) {
        for (const int id : std::as_const(ids))
            QFontDatabase::removeApplicationFont(id);
    }
}
