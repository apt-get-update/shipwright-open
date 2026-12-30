// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

#include "format.h"
#include "keeldconf.h"

#include <QElapsedTimer>
#include <QJSValue>
#include <QLocale>
#include <QRegularExpression>

namespace keel::clock {

Hours parse(const QString &text)
{
    // GVariant text: '24' (a string), or a bare number.
    QString value = text.trimmed();
    if (value.size() >= 2 && (value.startsWith(QLatin1Char('\'')) || value.startsWith(QLatin1Char('"'))))
        value = value.mid(1, value.size() - 2);
    if (value == QLatin1String("24"))
        return Hours::TwentyFour;
    if (value == QLatin1String("12"))
        return Hours::Twelve;
    return Hours::Locale;
}

Hours setting()
{
    static const QString key = QStringLiteral("/sailfish/i18n/lc_timeformat24h");
    // libdconf reads the mapped database (cheap; a change in Settings shows
    // at once). Through the `dconf` program (hosts without the library) the
    // value is kept for a few seconds; with KEEL_DCONF (tests) it is read
    // every time.
    if (dconf::usesLibrary() || qEnvironmentVariableIsSet("KEEL_DCONF"))
        return parse(dconf::read(key));
    static QElapsedTimer age;
    static Hours cached = Hours::Locale;
    if (!age.isValid() || age.hasExpired(5000)) {
        cached = dconf::available() ? parse(dconf::read(key)) : Hours::Locale;
        age.start();
    }
    return cached;
}

bool twentyFourHours(const QLocale &locale)
{
    switch (setting()) {
    case Hours::TwentyFour:
        return true;
    case Hours::Twelve:
        return false;
    case Hours::Locale:
        break;
    }
    // A 12-hour locale format has "h" and an AM/PM marker ("h:mm AP").
    const QString f = locale.timeFormat(QLocale::ShortFormat);
    return !(f.contains(QLatin1String("ap"), Qt::CaseInsensitive) && f.contains(QLatin1Char('h')));
}

QString adjust(const QString &format, Hours hours)
{
    if (hours == Hours::Locale)
        return format;
    // Only the unquoted parts are format ('klo' and the like stay as they
    // are). The AM/PM marker, when dropped, leaves a NUL that is removed
    // with the spaces around it below.
    QString out;
    bool quoted = false;
    bool sawHour = false;
    bool sawAmPm = false;
    for (qsizetype i = 0; i < format.size(); ++i) {
        const QChar ch = format.at(i);
        if (ch == QLatin1Char('\'')) {
            quoted = !quoted;
            out += ch;
        } else if (!quoted && (ch == QLatin1Char('h') || ch == QLatin1Char('H'))) {
            const qsizetype start = i;
            while (i + 1 < format.size() && format.at(i + 1) == ch)
                ++i;
            sawHour = true;
            // The locale's own hour field when it is already on that clock
            // ("H.mm" stays "H.mm"); else "HH" or "h".
            const bool upper = ch == QLatin1Char('H');
            if (upper == (hours == Hours::TwentyFour))
                out += format.mid(start, i - start + 1);
            else
                out += hours == Hours::TwentyFour ? QStringLiteral("HH") : QStringLiteral("h");
        } else if (!quoted && (ch == QLatin1Char('a') || ch == QLatin1Char('A')) && i + 1 < format.size()
                   && format.at(i + 1).toLower() == QLatin1Char('p')) {
            sawAmPm = true;
            out += hours == Hours::Twelve ? format.mid(i, 2) : QString(QChar(0));
            ++i;
        } else {
            out += ch;
        }
    }
    if (!sawHour)
        return format;
    if (hours == Hours::TwentyFour && sawAmPm) {
        static const QRegularExpression marker(QStringLiteral("\\s*\\x{0}\\s*"));
        // "h:mm AP" -> "HH:mm", "AP h:mm" -> "HH:mm", "d.M. h:mm AP" -> "d.M. HH:mm"
        out.replace(marker, QStringLiteral(" "));
        out = out.trimmed();
    }
    if (hours == Hours::Twelve && !sawAmPm)
        out += QStringLiteral(" AP");
    return out;
}

} // namespace keel::clock

namespace {

// The locale's formats for `type` on the clock the phone's setting asks for.
QString timeFormat(const QLocale &locale, QLocale::FormatType type)
{
    return keel::clock::adjust(locale.timeFormat(type), keel::clock::setting());
}

QString dateTimeFormat(const QLocale &locale, QLocale::FormatType type)
{
    return keel::clock::adjust(locale.dateTimeFormat(type), keel::clock::setting());
}

QDateTime toDateTime(const QVariant &value)
{
    QVariant v = value;
    if (v.userType() == qMetaTypeId<QJSValue>())
        v = v.value<QJSValue>().toVariant();
    if (v.typeId() == QMetaType::QDateTime)
        return v.toDateTime();
    if (v.typeId() == QMetaType::QDate)
        return v.toDate().startOfDay();
    if (v.typeId() == QMetaType::QString) {
        QDateTime dt = QDateTime::fromString(v.toString(), Qt::ISODateWithMs);
        if (!dt.isValid())
            dt = QDateTime::fromString(v.toString(), Qt::ISODate);
        if (!dt.isValid())
            dt = QDateTime::fromString(v.toString(), Qt::RFC2822Date);
        return dt;
    }
    if (v.canConvert<double>() && v.typeId() != QMetaType::Bool)
        return QDateTime::fromMSecsSinceEpoch(static_cast<qint64>(v.toDouble()));
    return QDateTime();
}

// The fields of a date format, for withoutField().
enum class Field { None, Weekday, Day, Month, Year };

struct FormatPart
{
    Field field;
    QString text; // the field's letters, or the text between two fields
};

QList<FormatPart> formatParts(const QString &format)
{
    QList<FormatPart> parts;
    QString between;
    bool quoted = false;
    for (qsizetype i = 0; i < format.size();) {
        const QChar ch = format.at(i);
        if (ch == QLatin1Char('\''))
            quoted = !quoted;
        if (quoted || (ch != QLatin1Char('d') && ch != QLatin1Char('M') && ch != QLatin1Char('y'))) {
            between += ch;
            ++i;
            continue;
        }
        const qsizetype start = i;
        while (i < format.size() && format.at(i) == ch)
            ++i;
        if (!between.isEmpty())
            parts.append({ Field::None, between });
        between.clear();
        const Field field = ch == QLatin1Char('y') ? Field::Year
            : ch == QLatin1Char('M')               ? Field::Month
            : i - start > 2                        ? Field::Weekday
                                                   : Field::Day;
        parts.append({ field, format.mid(start, i - start) });
    }
    if (!between.isEmpty())
        parts.append({ Field::None, between });
    return parts;
}

// `format` without one of its fields and what sets it off from the others:
// the text up to the next field ("dddd, d MMMM", "yyyy-MM-dd"), or, for the last
// one, from the separator before it on ("d MMMM yyyy" -> "d MMMM", but
// "dd.MM.yy" -> "dd.MM.").
QString withoutField(const QString &format, Field field)
{
    QList<FormatPart> parts = formatParts(format);
    qsizetype at = 0;
    while (at < parts.size() && parts.at(at).field != field)
        ++at;
    if (at == parts.size())
        return format;
    bool last = true;
    for (qsizetype i = at + 1; i < parts.size(); ++i)
        last = last && parts.at(i).field == Field::None;
    if (last) {
        parts.resize(at);
        if (!parts.isEmpty() && parts.constLast().field == Field::None) {
            static const QRegularExpression separator(QStringLiteral("[\\s,/\\x{60c}-]"));
            QString &before = parts.last().text;
            const qsizetype from = before.indexOf(separator);
            if (from >= 0)
                before.truncate(from);
            // Cut inside a quoted text: the whole of it goes.
            if (before.count(QLatin1Char('\'')) % 2)
                before.truncate(before.lastIndexOf(QLatin1Char('\'')));
        }
    } else {
        parts.removeAt(at);
        if (parts.at(at).field == Field::None)
            parts.removeAt(at);
    }
    QString out;
    for (const FormatPart &part : std::as_const(parts))
        out += part.text;
    return out.trimmed();
}

// The locale's date layouts Qt has no format type for.
QString dateFormat(const QLocale &locale, int formatType)
{
    QString format = locale.dateFormat(QLocale::LongFormat);
    if (formatType == KeelFormatter::DateMedium || formatType == KeelFormatter::DateMediumWithoutYear) {
        format = withoutField(format, Field::Weekday);
        format.replace(QLatin1String("MMMM"), QLatin1String("MMM"));
    }
    if (formatType == KeelFormatter::DateMediumWithoutYear || formatType == KeelFormatter::DateFullWithoutYear)
        format = withoutField(format, Field::Year);
    return format;
}

QString capitalized(const QString &text)
{
    return text.isEmpty() ? text : text.at(0).toUpper() + text.mid(1);
}

// The plural strings are tr(..., n) calls with "%n ...(s)" sources, so
// lupdate extracts them and translations supply every plural form of the
// language. Without a translation Qt returns the source with "(s)" left in;
// this turns that into the English singular or plural.
QString englishPlural(QString text, qint64 n)
{
    text.replace(QLatin1String("(s)"), n == 1 ? QString() : QStringLiteral("s"));
    return text;
}

} // namespace

QDateTime KeelFormatter::now() const
{
    return m_now.isValid() ? m_now : QDateTime::currentDateTime();
}

// The time between a date and now, in the largest whole unit of minutes,
// hours, days (below 28) and months.
QString KeelFormatter::elapsed(const QDateTime &from, const QDateTime &to, bool shortForm)
{
    const qint64 secs = from.secsTo(to);
    const bool future = secs < 0;
    const qint64 minutes = qAbs(secs) / 60;
    if (minutes == 0)
        return tr("now");
    if (minutes < 60) {
        const int n = static_cast<int>(minutes);
        if (shortForm)
            return future ? tr("in %n min", nullptr, n) : tr("%n min", nullptr, n);
        return englishPlural(future ? tr("in %n minute(s)", nullptr, n) : tr("%n minute(s) ago", nullptr, n), n);
    }
    const qint64 hours = minutes / 60;
    if (hours < 24) {
        const int n = static_cast<int>(hours);
        if (shortForm)
            return future ? tr("in %n h", nullptr, n) : tr("%n h", nullptr, n);
        return englishPlural(future ? tr("in %n hour(s)", nullptr, n) : tr("%n hour(s) ago", nullptr, n), n);
    }
    const qint64 days = hours / 24;
    if (days < 28) {
        const int n = static_cast<int>(days);
        if (shortForm)
            return future ? tr("in %n d", nullptr, n) : tr("%n d", nullptr, n);
        return englishPlural(future ? tr("in %n day(s)", nullptr, n) : tr("%n day(s) ago", nullptr, n), n);
    }
    const QDate first = future ? to.date() : from.date();
    const QDate second = future ? from.date() : to.date();
    int n = (second.year() - first.year()) * 12 + second.month() - first.month();
    if (second.day() < first.day())
        --n;
    n = qMax(1, n);
    if (shortForm)
        return future ? tr("in %n mo", nullptr, n) : tr("%n mo", nullptr, n);
    return englishPlural(future ? tr("in %n month(s)", nullptr, n) : tr("%n month(s) ago", nullptr, n), n);
}

QString KeelFormatter::formatDate(const QVariant &dateTime, int formatType) const
{
    const QDateTime dt = toDateTime(dateTime).toLocalTime();
    if (!dt.isValid())
        return QString();
    const QLocale locale;
    const QDateTime current = now().toLocalTime();
    const qint64 days = dt.date().daysTo(current.date());

    switch (formatType) {
    case Timepoint:
        return locale.toString(dt, dateTimeFormat(locale, QLocale::ShortFormat));
    case TimepointRelative:
        if (days == 0)
            return locale.toString(dt.time(), timeFormat(locale, QLocale::ShortFormat));
        if (days == 1)
            return tr("Yesterday");
        if (days > 1 && days < 7)
            return locale.standaloneDayName(dt.date().dayOfWeek(), QLocale::LongFormat);
        return locale.toString(dt.date(), dateFormat(locale, qAbs(days) < 365 ? DateMediumWithoutYear : DateMedium));
    case TimepointRelativeCurrentDay:
    case TimepointRelativeCurrentDayDetailed:
        qWarning("Format.formatDate: Formatter.TimepointRelativeCurrentDay%s is deprecated",
                 formatType == TimepointRelativeCurrentDayDetailed ? "Detailed" : "");
        if (days == 0)
            return locale.toString(dt.time(), timeFormat(locale, QLocale::ShortFormat));
        return locale.toString(dt.date(), QLocale::ShortFormat);
    case TimepointSectionRelative:
    case TimepointSectionHistorical:
        if (days == 0)
            return QString();
        if (days == 1)
            return capitalized(tr("Yesterday"));
        if (days > 1 && days < 7)
            return capitalized(locale.standaloneDayName(dt.date().dayOfWeek(), QLocale::LongFormat));
        if (formatType == TimepointSectionHistorical)
            return qAbs(days) < 365 ? capitalized(locale.standaloneMonthName(dt.date().month(), QLocale::LongFormat))
                                    : locale.toString(dt.date(), QStringLiteral("yyyy"));
        return capitalized(locale.toString(dt.date(), dateFormat(locale, qAbs(days) < 365 ? DateFullWithoutYear : DateFull)));
    case WeekdayNameStandalone:
        return locale.standaloneDayName(dt.date().dayOfWeek(), QLocale::LongFormat);
    case DurationElapsed:
    case TimeElapsed:
        return elapsed(dt, current, false);
    case DurationElapsedShort:
    case TimeElapsedShort:
        return elapsed(dt, current, true);
    case TimeValueTwelveHours:
        return locale.toString(dt.time(), QStringLiteral("h:mm AP"));
    case TimeValueTwentyFourHours:
        return locale.toString(dt.time(), QStringLiteral("HH:mm"));
    case TimeValue:
        return locale.toString(dt.time(), timeFormat(locale, QLocale::ShortFormat));
    case DateFull:
    case DateLong:
    case DateMedium:
    case DateMediumWithoutYear:
    case DateFullWithoutYear:
        return locale.toString(dt.date(), dateFormat(locale, formatType));
    case MonthNameStandalone:
        return locale.standaloneMonthName(dt.date().month(), QLocale::LongFormat);
    case MonthNameStandaloneShort:
        return locale.standaloneMonthName(dt.date().month(), QLocale::ShortFormat);
    default:
        qWarning("Format.formatDate: unknown format type %d", formatType);
        return QString();
    }
}

QString KeelFormatter::formatArticle(int articleType) const
{
    const QLocale locale;
    return articleType == PostMeridiemIndicator ? locale.pmText() : locale.amText();
}

QString KeelFormatter::formatDuration(int seconds, int formatType) const
{
    const bool negative = seconds < 0;
    const int total = negative ? -seconds : seconds;
    const int h = total / 3600;
    const int m = (total % 3600) / 60;
    const int s = total % 60;
    const bool isLong = formatType == DurationLong || (formatType != DurationShort && h > 0);
    const QString out = isLong
        ? QStringLiteral("%1:%2:%3").arg(h).arg(m, 2, 10, QLatin1Char('0')).arg(s, 2, 10, QLatin1Char('0'))
        : QStringLiteral("%1:%2").arg(m).arg(s, 2, 10, QLatin1Char('0'));
    return negative ? QStringLiteral("-") + out : out;
}

QString KeelFormatter::formatFileSize(qlonglong bytes, int precision) const
{
    const QLocale locale;
    if (bytes < 100)
        return tr("%1 B").arg(locale.toString(bytes));
    // kB, MB, GB, TB (powers of 1024): the next one from 99.95 kB, 999.95 MB
    // and 999.95 GB on.
    double value = static_cast<double>(bytes) / 1024;
    int power = 1;
    while (power < 4 && value >= (power == 1 ? 99.95 : 999.95)) {
        value /= 1024;
        ++power;
    }
    // The unit's symbol in the language, from QLocale's text for one of it
    // ("1 kB").
    const QString one = locale.formattedDataSize(Q_INT64_C(1) << (10 * power), 0, QLocale::DataSizeTraditionalFormat);
    return locale.toString(value, 'f', qMax(0, precision)) + one.mid(one.indexOf(QLatin1Char(' ')));
}

QString KeelFormatter::formatText(const QString &input, int formatType) const
{
    // Decompose and drop what is not 7-bit ASCII (accents, mostly).
    QString ascii;
    const QString decomposed = input.normalized(QString::NormalizationForm_KD);
    for (const QChar c : decomposed) {
        if (c.unicode() < 128)
            ascii.append(c);
    }
    if (formatType == PortableFilename) {
        static const QRegularExpression notPortable(QStringLiteral("[^A-Za-z0-9._-]"));
        ascii.replace(notPortable, QStringLiteral("_"));
    }
    return ascii;
}
