// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Format (singleton) and Formatter (enum holder), as in Silica 1.2 (names,
// enum values, and which form a date, duration or size takes); clean-room.
// The layout of the dates is Keel's own, built on QLocale.
//
//   Timepoint                 date and time
//   TimepointRelative         today the time, yesterday the word, then up to
//                             6 days back the weekday, within a year the day
//                             and month, else the medium date
//   TimepointSectionRelative  a list's section: today nothing, yesterday the
//                             word, up to 6 days back the weekday, within a
//                             year the full date without its year, else the
//                             full date; begins with a capital
//   TimepointSectionHistorical  the same up to 6 days back, then the month's
//                             name up to 364 days, then the year
//   TimepointRelativeCurrentDay, ...Detailed  deprecated (each use warns):
//                             today the time, else the short date
//   DurationElapsed = TimeElapsed, and shorter DurationElapsedShort =
//   TimeElapsedShort          the time since (or until) a date in whole
//                             minutes, hours, days (below 28) or months
//   DateFull, DateLong        the locale's long date
//   DateMedium                without the weekday, the month shortened
//   ...WithoutYear            the same without the year
//   an unknown type           a warning and no text
//
// formatDuration: Short is m:ss, without the hours; Long is h:mm:ss; Auto (one
// argument) is Short below an hour, else Long.
// formatFileSize: one decimal, or as many as asked for; bytes below 100, then
// kB below 99.95, MB and GB below 999.95, then TB (powers of 1024).
//
// DurationShort and DurationLong were in FormatType, with other values. QML
// compiled against that Keel looks them up there by name, finds nothing and
// passes -1: any unknown duration type is Auto.
#ifndef KEEL_FORMAT_H
#define KEEL_FORMAT_H

#include <QDateTime>
#include <QLocale>
#include <QObject>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

namespace keel::clock {

// The phone's 12/24-hour setting (Settings > Time and date > 24-hour clock):
// dconf /sailfish/i18n/lc_timeformat24h, '24' or '12'. Unset or anything
// else follows the locale, as Sailfish does.
enum class Hours { Locale, Twelve, TwentyFour };
Hours setting();
// The setting as dconf prints it ('24', '12', 24) -> Hours.
Hours parse(const QString &text);
// Whether times are shown on a 24-hour clock in `locale`, after the setting.
bool twentyFourHours(const QLocale &locale);
// `format` (a QLocale/QDateTime format string) on the clock `hours` asks
// for: "h:mm AP" <-> "HH:mm", keeping the locale's separators and quoted
// literal text.
QString adjust(const QString &format, Hours hours);

} // namespace keel::clock

class KeelFormatter : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Formatter)
    QML_UNCREATABLE("Formatter is an enum holder; use the Format singleton")

public:
    enum FormatType {
        Timepoint = 0,
        TimepointRelative = 1,
        TimepointRelativeCurrentDay = 2,
        TimepointRelativeCurrentDayDetailed = 3,
        TimepointSectionRelative = 4,
        TimepointSectionHistorical = 5,
        WeekdayNameStandalone = 6,
        DurationElapsed = 7,
        DurationElapsedShort = 8,
        TimeElapsed = 9,
        TimeElapsedShort = 10,
        TimeValueTwelveHours = 11,
        TimeValueTwentyFourHours = 12,
        TimeValue = 13,
        DateFull = 14,
        DateLong = 15,
        MonthNameStandalone = 16,
        MonthNameStandaloneShort = 17,
        DateMedium = 18,
        DateMediumWithoutYear = 19,
        DateFullWithoutYear = 20,
        CallTimeRelative = TimepointRelative // older Silica's name
    };
    Q_ENUM(FormatType)

    enum DurationType {
        DurationAuto = 0,
        DurationShort = 1,
        DurationLong = 2
    };
    Q_ENUM(DurationType)

    enum ArticleType {
        AnteMeridiemIndicator = 0,
        PostMeridiemIndicator = 1
    };
    Q_ENUM(ArticleType)

    enum TextFormatType {
        Ascii7Bit = 0,
        PortableFilename = 1
    };
    Q_ENUM(TextFormatType)

    using QObject::QObject;

    // dateTime: a JS Date, a QDateTime or an ISO 8601 string.
    Q_INVOKABLE QString formatDate(const QVariant &dateTime, int formatType) const;
    Q_INVOKABLE QString formatArticle(int articleType) const;
    Q_INVOKABLE QString formatDuration(int seconds, int formatType = DurationAuto) const;
    Q_INVOKABLE QString formatFileSize(qlonglong bytes, int precision = 1) const;
    Q_INVOKABLE QString formatText(const QString &input, int formatType) const;

    // For tests: the "now" relative formats compare against (invalid: the
    // current time).
    Q_INVOKABLE void _setReferenceTime(const QDateTime &now) { m_now = now; }

private:
    static QString elapsed(const QDateTime &from, const QDateTime &to, bool shortForm);
    QDateTime now() const;
    QDateTime m_now;
};

class KeelFormat : public KeelFormatter
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Format)
    QML_SINGLETON

public:
    using KeelFormatter::KeelFormatter;
};

#endif
