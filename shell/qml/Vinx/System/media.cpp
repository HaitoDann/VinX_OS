#include "media.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusVariant>
#include <QDBusArgument>
#include <QDateTime>

namespace {
const QString kPrefix = QStringLiteral("org.mpris.MediaPlayer2.");
const QString kPath = QStringLiteral("/org/mpris/MediaPlayer2");
const QString kPlayer = QStringLiteral("org.mpris.MediaPlayer2.Player");
const QString kProps = QStringLiteral("org.freedesktop.DBus.Properties");

// Valeurs D-Bus imbriquées (a{sv} reçu en QDBusArgument) → QVariantMap.
QVariantMap toMap(const QVariant &v)
{
    if (v.canConvert<QDBusArgument>()) {
        QVariantMap m;
        v.value<QDBusArgument>() >> m;
        return m;
    }
    return v.toMap();
}
} // namespace

Media::Media(QObject *parent) : QObject(parent)
{
    m_tick.setInterval(1000);
    connect(&m_tick, &QTimer::timeout, this, &Media::positionChanged);
    if (qEnvironmentVariableIntValue("VINX_MEDIA_DEMO") == 1) {
        m_demo = true;
        m_service = QStringLiteral("demo");
        m_status = QStringLiteral("Playing");
        m_title = QStringLiteral("Clair de lune");
        m_artist = QStringLiteral("Claude Debussy");
        m_player = QStringLiteral("Spotify");
        m_canNext = m_canPrev = true;
        m_length = 302;
        m_pos = 127;
        m_posStamp = QDateTime::currentMSecsSinceEpoch();
        return;
    }
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;
    bus.connect(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"), QStringLiteral("org.freedesktop.DBus"),
                QStringLiteral("NameOwnerChanged"), this, SLOT(onNameOwnerChanged(QString, QString, QString)));
    // Changements de tous les lecteurs (filtrés ensuite sur l'interface Player).
    bus.connect(QString(), kPath, kProps, QStringLiteral("PropertiesChanged"), this,
                SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
    scan();
}

QVariantMap Media::parseMetadata(const QVariantMap &meta)
{
    QString artist;
    const QVariant a = meta.value(QStringLiteral("xesam:artist"));
    artist = a.typeId() == QMetaType::QStringList ? a.toStringList().join(QStringLiteral(", ")) : a.toString();
    QString title = meta.value(QStringLiteral("xesam:title")).toString();
    if (title.isEmpty()) {   // fichier sans étiquettes : son nom
        const QUrl u(meta.value(QStringLiteral("xesam:url")).toString());
        title = u.fileName();
    }
    return {{QStringLiteral("title"), title}, {QStringLiteral("artist"), artist},
            {QStringLiteral("art"), meta.value(QStringLiteral("mpris:artUrl")).toString()},
            {QStringLiteral("length"), meta.value(QStringLiteral("mpris:length")).toLongLong() / 1e6},
            {QStringLiteral("trackId"), meta.value(QStringLiteral("mpris:trackid")).value<QDBusObjectPath>().path()}};
}

void Media::scan()
{
    QDBusConnectionInterface *iface = QDBusConnection::sessionBus().interface();
    if (!iface)
        return;
    m_services.clear();
    for (const QString &n : iface->registeredServiceNames().value())
        if (n.startsWith(kPrefix))
            m_services << n;
    // Le lecteur qui joue d'abord ; sinon on garde l'actuel s'il existe encore, sinon le premier.
    QString pick;
    for (const QString &s : std::as_const(m_services)) {
        QDBusInterface p(s, kPath, kPlayer);
        if (p.property("PlaybackStatus").toString() == QLatin1String("Playing")) {
            pick = s;
            break;
        }
    }
    if (pick.isEmpty())
        pick = m_services.contains(m_service) ? m_service : m_services.value(0);
    if (pick.isEmpty()) {
        if (!m_service.isEmpty()) {
            m_service.clear();
            m_tick.stop();
            Q_EMIT changed();
        }
        return;
    }
    readPlayer(pick);
}

void Media::readPlayer(const QString &service)
{
    m_service = service;
    QDBusInterface root(service, kPath, QStringLiteral("org.mpris.MediaPlayer2"));
    m_player = root.property("Identity").toString();
    if (m_player.isEmpty())
        m_player = service.mid(kPrefix.size()).section(QLatin1Char('.'), 0, 0);
    QDBusMessage msg = QDBusMessage::createMethodCall(service, kPath, kProps, QStringLiteral("GetAll"));
    msg << kPlayer;
    const QDBusReply<QVariantMap> r = QDBusConnection::sessionBus().call(msg, QDBus::Block, 1500);
    const QVariantMap props = r.isValid() ? r.value() : QVariantMap();
    m_status = props.value(QStringLiteral("PlaybackStatus")).toString();
    m_canNext = props.value(QStringLiteral("CanGoNext")).toBool();
    m_canPrev = props.value(QStringLiteral("CanGoPrevious")).toBool();
    const QVariantMap md = parseMetadata(toMap(props.value(QStringLiteral("Metadata"))));
    m_title = md.value(QStringLiteral("title")).toString();
    m_artist = md.value(QStringLiteral("artist")).toString();
    m_art = QUrl(md.value(QStringLiteral("art")).toString());
    m_length = md.value(QStringLiteral("length")).toDouble();
    m_trackId = md.value(QStringLiteral("trackId")).toString();
    m_pos = props.value(QStringLiteral("Position")).toLongLong() / 1e6;
    m_posStamp = QDateTime::currentMSecsSinceEpoch();
    if (playing()) m_tick.start(); else m_tick.stop();
    Q_EMIT changed();
    Q_EMIT positionChanged();
}

double Media::position() const
{
    double p = m_pos;
    if (playing())
        p += (QDateTime::currentMSecsSinceEpoch() - m_posStamp) / 1000.0;
    return m_length > 0 ? qMin(p, m_length) : p;
}

void Media::onPropertiesChanged(const QString &iface, const QVariantMap &, const QStringList &)
{
    if (iface != kPlayer)
        return;
    // L'expéditeur n'est pas connu ici (nom unique) : on relit les lecteurs, c'est peu coûteux.
    scan();
}

void Media::onNameOwnerChanged(const QString &name, const QString &, const QString &)
{
    if (name.startsWith(kPrefix))
        QTimer::singleShot(300, this, &Media::scan);   // le temps que le lecteur publie ses propriétés
}

void Media::call(const QString &method, const QVariantList &args)
{
    if (m_demo) {
        if (method == QLatin1String("PlayPause")) {
            m_pos = position();
            m_posStamp = QDateTime::currentMSecsSinceEpoch();
            m_status = playing() ? QStringLiteral("Paused") : QStringLiteral("Playing");
            Q_EMIT changed();
        }
        return;
    }
    if (m_service.isEmpty())
        return;
    QDBusMessage msg = QDBusMessage::createMethodCall(m_service, kPath, kPlayer, method);
    msg.setArguments(args);
    QDBusConnection::sessionBus().asyncCall(msg);
}

void Media::playPause() { call(QStringLiteral("PlayPause")); }
void Media::next() { call(QStringLiteral("Next")); }
void Media::previous() { call(QStringLiteral("Previous")); }

void Media::seek(double seconds)
{
    if (m_trackId.isEmpty() || m_length <= 0)
        return;
    call(QStringLiteral("SetPosition"), {QVariant::fromValue(QDBusObjectPath(m_trackId)), qlonglong(seconds * 1e6)});
    m_pos = seconds;
    m_posStamp = QDateTime::currentMSecsSinceEpoch();
    Q_EMIT positionChanged();
}

void Media::raise()
{
    if (m_demo || m_service.isEmpty())
        return;
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(m_service, kPath, QStringLiteral("org.mpris.MediaPlayer2"), QStringLiteral("Raise")));
}
