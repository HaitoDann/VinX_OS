#include "agenda.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QUuid>

namespace {
const QStringList kColors{QStringLiteral("#4C8DF6"), QStringLiteral("#E8A31C"), QStringLiteral("#B05BE0"),
                          QStringLiteral("#E5532E"), QStringLiteral("#1BA6A6")};

QString readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

QSettings &settings()
{
    static QSettings s(QSettings::IniFormat, QSettings::UserScope, QStringLiteral("vinx"), QStringLiteral("shell"));
    return s;
}
} // namespace

Agenda::Agenda(QObject *parent)
    : QObject(parent)
{
    m_local = ics::parse(readAll(localFile()));
    loadSources();
    m_timer.setInterval(30 * 60 * 1000);
    connect(&m_timer, &QTimer::timeout, this, &Agenda::refresh);
    // Réseau seulement dans le bureau (pas dans les tests ni les applications).
    if (qEnvironmentVariableIntValue("VINX_SHELL_PROCESS") == 1) {
        m_timer.start();
        QTimer::singleShot(20 * 1000, this, &Agenda::refresh);
    }
}

QString Agenda::localFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/vinx/agenda.ics");
}

QString Agenda::cacheFile(const QString &url)
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/vinx/agenda/")
           + QString::fromLatin1(QCryptographicHash::hash(url.toUtf8(), QCryptographicHash::Sha1).toHex()) + QStringLiteral(".ics");
}

void Agenda::loadSources()
{
    settings().sync();
    m_sources.clear();
    const QJsonArray a = QJsonDocument::fromJson(settings().value(QStringLiteral("agenda/sources")).toString().toUtf8()).array();
    for (const QJsonValue &v : a) {
        const QJsonObject o = v.toObject();
        Source s{o.value(QStringLiteral("name")).toString(), o.value(QStringLiteral("url")).toString(),
                 o.value(QStringLiteral("color")).toString(), {}, {}};
        s.events = ics::parse(readAll(cacheFile(s.url)));   // dernière copie, en attendant le réseau
        m_sources << s;
    }
}

void Agenda::saveSources() const
{
    QJsonArray a;
    for (const Source &s : m_sources)
        a.append(QJsonObject{{QStringLiteral("name"), s.name}, {QStringLiteral("url"), s.url}, {QStringLiteral("color"), s.color}});
    settings().setValue(QStringLiteral("agenda/sources"), QString::fromUtf8(QJsonDocument(a).toJson(QJsonDocument::Compact)));
    settings().sync();
}

void Agenda::saveLocal() const
{
    QDir().mkpath(QFileInfo(localFile()).absolutePath());
    QSaveFile f(localFile());
    if (f.open(QIODevice::WriteOnly)) {
        f.write(ics::serialize(m_local).toUtf8());
        f.commit();
    }
}

QVariantList Agenda::sources() const
{
    QVariantList out;
    for (const Source &s : m_sources)
        out.append(QVariantMap{{QStringLiteral("name"), s.name}, {QStringLiteral("url"), s.url},
                               {QStringLiteral("color"), s.color}, {QStringLiteral("error"), s.error},
                               {QStringLiteral("count"), s.events.size()}});
    return out;
}

QVariantList Agenda::collect(const QDateTime &from, const QDateTime &to) const
{
    struct Row { QDateTime start; QVariantMap map; };
    QList<Row> rows;
    auto add = [&](const QList<ics::Event> &events, const QString &source, const QString &color, bool local) {
        for (const ics::Occurrence &o : ics::occurrences(events, from, to))
            rows.append({o.start, QVariantMap{{QStringLiteral("uid"), o.event->uid}, {QStringLiteral("title"), o.event->summary},
                                              {QStringLiteral("location"), o.event->location}, {QStringLiteral("start"), o.start},
                                              {QStringLiteral("end"), o.end}, {QStringLiteral("allDay"), o.event->allDay},
                                              {QStringLiteral("color"), color}, {QStringLiteral("source"), source},
                                              {QStringLiteral("local"), local}}});
    };
    add(m_local, tr("Sur cet ordinateur"), QString(), true);
    for (const Source &s : m_sources)
        add(s.events, s.name, s.color, false);
    // Journée entière d'abord, puis par heure.
    std::stable_sort(rows.begin(), rows.end(), [](const Row &a, const Row &b) {
        const bool ad = a.map.value(QStringLiteral("allDay")).toBool(), bd = b.map.value(QStringLiteral("allDay")).toBool();
        if (a.start.date() != b.start.date()) return a.start < b.start;
        if (ad != bd) return ad;
        return a.start < b.start;
    });
    QVariantList out;
    for (const Row &r : rows)
        out.append(r.map);
    return out;
}

QVariantList Agenda::eventsOn(const QDate &day) const
{
    return collect(QDateTime(day, QTime(0, 0)), QDateTime(day.addDays(1), QTime(0, 0)));
}

QVariantList Agenda::upcoming(int days, int max) const
{
    const QDateTime now = QDateTime::currentDateTime();
    QVariantList all = collect(now, QDateTime(now.date().addDays(days), QTime(0, 0)));
    return all.mid(0, max);
}

QVariantList Agenda::markedDays(int year, int month) const
{
    const QDate first(year, month, 1);
    QVariantList out;
    QList<int> seen;
    for (const QVariant &v : collect(QDateTime(first, QTime(0, 0)), QDateTime(first.addMonths(1), QTime(0, 0)))) {
        const QVariantMap m = v.toMap();
        QDate d = m.value(QStringLiteral("start")).toDateTime().date();
        const QDate end = m.value(QStringLiteral("end")).toDateTime().addSecs(-1).date();
        for (; d <= end; d = d.addDays(1))
            if (d.month() == month && d.year() == year && !seen.contains(d.day()))
                seen << d.day();
    }
    std::sort(seen.begin(), seen.end());
    for (int d : seen)
        out << d;
    return out;
}

bool Agenda::addEvent(const QString &title, const QDate &day, const QString &startTime, const QString &endTime, const QString &location)
{
    if (title.trimmed().isEmpty() || !day.isValid())
        return false;
    ics::Event e;
    e.uid = QUuid::createUuid().toString(QUuid::WithoutBraces) + QStringLiteral("@vinx");
    e.summary = title.trimmed();
    e.location = location.trimmed();
    const QTime s = QTime::fromString(startTime.trimmed(), QStringLiteral("H:mm"));
    if (!s.isValid()) {
        e.allDay = true;
        e.start = QDateTime(day, QTime(0, 0));
        e.end = e.start.addDays(1);
    } else {
        e.start = QDateTime(day, s);
        const QTime en = QTime::fromString(endTime.trimmed(), QStringLiteral("H:mm"));
        e.end = en.isValid() && en > s ? QDateTime(day, en) : e.start.addSecs(3600);
    }
    m_local << e;
    saveLocal();
    bump();
    return true;
}

void Agenda::removeEvent(const QString &uid)
{
    for (int i = 0; i < m_local.size(); ++i)
        if (m_local.at(i).uid == uid) {
            m_local.removeAt(i);
            saveLocal();
            bump();
            return;
        }
}

bool Agenda::addSource(const QString &name, const QString &url)
{
    const QString u = ics::normalizeUrl(url);
    if (u.isEmpty())
        return false;
    for (const Source &s : m_sources)
        if (s.url == u)
            return true;
    m_sources << Source{name.trimmed().isEmpty() ? QUrl(u).host() : name.trimmed(), u,
                        kColors.at(m_sources.size() % kColors.size()), {}, {}};
    saveSources();
    bump();
    fetch(m_sources.size() - 1);
    return true;
}

void Agenda::removeSource(const QString &url)
{
    for (int i = 0; i < m_sources.size(); ++i)
        if (m_sources.at(i).url == url) {
            QFile::remove(cacheFile(url));
            m_sources.removeAt(i);
            saveSources();
            bump();
            return;
        }
}

void Agenda::refresh()
{
    for (int i = 0; i < m_sources.size(); ++i)
        fetch(i);
}

void Agenda::fetch(int index)
{
    if (!m_net)
        m_net = new QNetworkAccessManager(this);
    const QString url = m_sources.at(index).url;
    QNetworkRequest req{QUrl(url)};
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    QNetworkReply *reply = m_net->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, url] {
        reply->deleteLater();
        for (Source &s : m_sources) {
            if (s.url != url)
                continue;
            const QByteArray data = reply->readAll();
            if (reply->error() != QNetworkReply::NoError || !data.contains("BEGIN:VCALENDAR")) {
                s.error = reply->error() != QNetworkReply::NoError ? tr("Inaccessible pour le moment")
                                                                   : tr("Cette adresse ne donne pas un agenda iCal");
            } else {
                s.error.clear();
                s.events = ics::parse(QString::fromUtf8(data));
                QDir().mkpath(QFileInfo(cacheFile(url)).absolutePath());
                QSaveFile f(cacheFile(url));
                if (f.open(QIODevice::WriteOnly)) {
                    f.write(data);
                    f.commit();
                }
            }
            bump();
        }
    });
}
