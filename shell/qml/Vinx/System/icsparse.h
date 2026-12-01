#pragma once

#include <QDateTime>
#include <QList>
#include <QString>
#include <QStringList>
#include <QTimeZone>

// Agenda (ADR 0060) : lecture et écriture du format iCalendar (RFC 5545), le strict nécessaire
// pour afficher des rendez-vous : événements, journée entière, répétitions simples.
// Testé dans tests/tst_agenda.cpp.
namespace ics {

struct Event {
    QString uid, summary, location;
    QDateTime start, end;       // heure locale
    bool allDay = false;
    // Répétition (RRULE) : "" (aucune), DAILY, WEEKLY, MONTHLY, YEARLY.
    QString freq;
    int interval = 1;
    int count = 0;              // 0 : sans limite de nombre
    QDate until;                // invalide : sans date de fin
    QList<QDate> exdates;
};

struct Occurrence {
    const Event *event;
    QDateTime start, end;
};

// Lignes « repliées » (suite commençant par une espace ou une tabulation) : recollées.
inline QStringList unfold(const QString &text)
{
    QStringList out;
    for (QString line : text.split(QLatin1Char('\n'))) {
        if (line.endsWith(QLatin1Char('\r')))
            line.chop(1);
        if (!out.isEmpty() && (line.startsWith(QLatin1Char(' ')) || line.startsWith(QLatin1Char('\t'))))
            out.last() += line.mid(1);
        else if (!line.isEmpty())
            out << line;
    }
    return out;
}

inline QString unescape(QString v)
{
    v.replace(QLatin1String("\\n"), QLatin1String("\n")).replace(QLatin1String("\\N"), QLatin1String("\n"));
    v.replace(QLatin1String("\\,"), QLatin1String(",")).replace(QLatin1String("\\;"), QLatin1String(";"));
    v.replace(QLatin1String("\\\\"), QLatin1String("\\"));
    return v;
}

inline QString escape(QString v)
{
    v.replace(QLatin1String("\\"), QLatin1String("\\\\")).replace(QLatin1String(";"), QLatin1String("\\;"));
    v.replace(QLatin1String(","), QLatin1String("\\,")).replace(QLatin1String("\n"), QLatin1String("\\n"));
    return v;
}

// « DTSTART;TZID=Europe/Paris:20261201T150000 », « DTSTART:20261201T140000Z », « DTSTART;VALUE=DATE:20261201 ».
inline QDateTime parseDate(const QString &params, const QString &value, bool *dateOnly = nullptr)
{
    const QString v = value.trimmed();
    if (v.size() == 8) {
        if (dateOnly)
            *dateOnly = true;
        return QDateTime(QDate::fromString(v, QStringLiteral("yyyyMMdd")), QTime(0, 0));
    }
    if (dateOnly)
        *dateOnly = false;
    QDateTime dt = QDateTime::fromString(v.left(15), QStringLiteral("yyyyMMdd'T'HHmmss"));
    if (!dt.isValid())
        return {};
    if (v.endsWith(QLatin1Char('Z'))) {
        dt.setTimeZone(QTimeZone::utc());
        return dt.toLocalTime();
    }
    const int tz = params.indexOf(QLatin1String("TZID="));
    if (tz >= 0) {
        const QTimeZone zone(params.mid(tz + 5).section(QLatin1Char(';'), 0, 0).remove(QLatin1Char('"')).toUtf8());
        if (zone.isValid()) {
            dt.setTimeZone(zone);
            return dt.toLocalTime();
        }
    }
    return dt;   // heure « flottante » : locale
}

inline QList<Event> parse(const QString &text)
{
    QList<Event> events;
    Event cur;
    bool in = false;
    int depth = 0;   // VALARM et autres sous-composants ignorés
    for (const QString &line : unfold(text)) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon < 0)
            continue;
        const QString head = line.left(colon);
        const QString name = head.section(QLatin1Char(';'), 0, 0).toUpper();
        const QString params = head.section(QLatin1Char(';'), 1);
        const QString value = line.mid(colon + 1);
        if (name == QLatin1String("BEGIN")) {
            if (value.trimmed() == QLatin1String("VEVENT")) { in = true; depth = 0; cur = Event(); }
            else if (in) ++depth;
            continue;
        }
        if (name == QLatin1String("END")) {
            if (in && depth > 0) { --depth; continue; }
            if (in && value.trimmed() == QLatin1String("VEVENT")) {
                in = false;
                if (cur.start.isValid()) {
                    if (!cur.end.isValid() || cur.end <= cur.start)
                        cur.end = cur.allDay ? cur.start.addDays(1) : cur.start.addSecs(3600);
                    events << cur;
                }
            }
            continue;
        }
        if (!in || depth > 0)
            continue;
        if (name == QLatin1String("UID")) cur.uid = value.trimmed();
        else if (name == QLatin1String("SUMMARY")) cur.summary = unescape(value).trimmed();
        else if (name == QLatin1String("LOCATION")) cur.location = unescape(value).trimmed();
        else if (name == QLatin1String("DTSTART")) cur.start = parseDate(params, value, &cur.allDay);
        else if (name == QLatin1String("DTEND")) cur.end = parseDate(params, value);
        else if (name == QLatin1String("EXDATE")) {
            for (const QString &d : value.split(QLatin1Char(',')))
                cur.exdates << parseDate(params, d).date();
        } else if (name == QLatin1String("RRULE")) {
            for (const QString &part : value.split(QLatin1Char(';'))) {
                const QString k = part.section(QLatin1Char('='), 0, 0).toUpper();
                const QString v = part.section(QLatin1Char('='), 1);
                if (k == QLatin1String("FREQ")) cur.freq = v.toUpper();
                else if (k == QLatin1String("INTERVAL")) cur.interval = qMax(1, v.toInt());
                else if (k == QLatin1String("COUNT")) cur.count = v.toInt();
                else if (k == QLatin1String("UNTIL")) cur.until = parseDate({}, v).date();
            }
            static const QStringList known{QStringLiteral("DAILY"), QStringLiteral("WEEKLY"), QStringLiteral("MONTHLY"), QStringLiteral("YEARLY")};
            if (!known.contains(cur.freq))
                cur.freq.clear();
        }
    }
    return events;
}

inline QDateTime advance(const QDateTime &dt, const Event &e, int n)
{
    if (e.freq == QLatin1String("DAILY")) return dt.addDays(qint64(n) * e.interval);
    if (e.freq == QLatin1String("WEEKLY")) return dt.addDays(qint64(n) * 7 * e.interval);
    if (e.freq == QLatin1String("MONTHLY")) return dt.addMonths(n * e.interval);
    return dt.addYears(n * e.interval);
}

// Occurrences qui touchent l'intervalle [from, to[, triées par début.
inline QList<Occurrence> occurrences(const QList<Event> &events, const QDateTime &from, const QDateTime &to)
{
    QList<Occurrence> out;
    for (const Event &e : events) {
        const qint64 length = e.start.secsTo(e.end);
        if (e.freq.isEmpty()) {
            if (e.start < to && e.end > from)
                out.append({&e, e.start, e.end});
            continue;
        }
        // Saut direct près de « from » pour les répétitions anciennes (anniversaires depuis 1990…).
        int n = 0;
        if (e.count == 0 && e.start < from) {
            const qint64 days = e.start.daysTo(from);
            if (e.freq == QLatin1String("DAILY")) n = int(days / e.interval);
            else if (e.freq == QLatin1String("WEEKLY")) n = int(days / (7 * e.interval));
            else if (e.freq == QLatin1String("MONTHLY")) n = int(days / (31 * e.interval));
            else n = int(days / (366 * e.interval));
            n = qMax(0, n - 1);
        }
        for (int guard = 0; guard < 5000; ++guard, ++n) {
            if (e.count > 0 && n >= e.count)
                break;
            const QDateTime s = advance(e.start, e, n);
            if (s >= to || (e.until.isValid() && s.date() > e.until))
                break;
            const QDateTime en = s.addSecs(length);
            if (en > from && !e.exdates.contains(s.date()))
                out.append({&e, s, en});
        }
    }
    std::sort(out.begin(), out.end(), [](const Occurrence &a, const Occurrence &b) { return a.start < b.start; });
    return out;
}

// Calendrier local VinX : événements simples (sans répétition).
inline QString serialize(const QList<Event> &events)
{
    QString s = QStringLiteral("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//VinX OS//Agenda//FR\r\n");
    for (const Event &e : events) {
        s += QStringLiteral("BEGIN:VEVENT\r\nUID:%1\r\nSUMMARY:%2\r\n").arg(e.uid, escape(e.summary));
        if (!e.location.isEmpty())
            s += QStringLiteral("LOCATION:%1\r\n").arg(escape(e.location));
        if (e.allDay)
            s += QStringLiteral("DTSTART;VALUE=DATE:%1\r\nDTEND;VALUE=DATE:%2\r\n")
                     .arg(e.start.date().toString(QStringLiteral("yyyyMMdd")), e.end.date().toString(QStringLiteral("yyyyMMdd")));
        else
            s += QStringLiteral("DTSTART:%1\r\nDTEND:%2\r\n")
                     .arg(e.start.toString(QStringLiteral("yyyyMMdd'T'HHmmss")), e.end.toString(QStringLiteral("yyyyMMdd'T'HHmmss")));
        s += QStringLiteral("END:VEVENT\r\n");
    }
    return s + QStringLiteral("END:VCALENDAR\r\n");
}

// Adresse d'abonnement : webcal:// → https://.
inline QString normalizeUrl(const QString &url)
{
    QString u = url.trimmed();
    if (u.startsWith(QLatin1String("webcal://"), Qt::CaseInsensitive))
        u = QStringLiteral("https://") + u.mid(9);
    return u.startsWith(QLatin1String("https://")) || u.startsWith(QLatin1String("http://")) ? u : QString();
}

} // namespace ics
