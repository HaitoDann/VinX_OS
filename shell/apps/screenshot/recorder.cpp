#include "recorder.h"
#include "recordpipeline.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusUnixFileDescriptor>
#include <QDBusArgument>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QScreen>
#include <QStandardPaths>
#include <QUrl>

#include <csignal>
#include <unistd.h>

namespace {
const QString kPortal = QStringLiteral("org.freedesktop.portal.Desktop");
const QString kPath = QStringLiteral("/org/freedesktop/portal/desktop");
const QString kCast = QStringLiteral("org.freedesktop.portal.ScreenCast");
}

Recorder::Recorder(QObject *parent)
    : QObject(parent)
{
}

QString Recorder::request(const QString &method, const QList<QVariant> &args, QVariantMap options)
{
    auto bus = QDBusConnection::sessionBus();
    const QString token = QStringLiteral("vinx%1").arg(++m_token);
    options.insert(QStringLiteral("handle_token"), token);
    // Chemin de la réponse : connu d'avance, on s'y abonne avant l'appel (pas de réponse perdue).
    const QString sender = bus.baseService().mid(1).replace(QLatin1Char('.'), QLatin1Char('_'));
    const QString path = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2").arg(sender, token);
    bus.connect(kPortal, path, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"), this, SLOT(onResponse(uint,QVariantMap)));
    auto msg = QDBusMessage::createMethodCall(kPortal, kPath, kCast, method);
    QList<QVariant> all = args;
    all << options;
    msg.setArguments(all);
    const QDBusMessage reply = bus.call(msg, QDBus::Block, 10000);
    if (reply.type() != QDBusMessage::ReplyMessage) {
        fail(tr("Le partage d'écran du système ne répond pas (%1).").arg(reply.errorMessage()));
        return {};
    }
    return path;
}

void Recorder::start(const QString &source, const QString &screenName, const QRect &zone, bool microphone, bool desktopAudio)
{
    if (m_step != Idle || m_process)
        return;
    m_source = source;
    m_screen = screenName;
    m_zone = zone;
    m_mic = microphone;
    m_desktop = desktopAudio;
    m_step = Creating;
    request(QStringLiteral("CreateSession"), {}, {{QStringLiteral("session_handle_token"), QStringLiteral("vinxsession%1").arg(m_token + 1)}});
}

void Recorder::onResponse(uint code, const QVariantMap &results)
{
    if (code != 0) {
        // 1 : annulé par l'utilisateur (fenêtre de choix fermée).
        if (code == 1) { m_step = Idle; Q_EMIT failed(QString()); }
        else fail(tr("Le partage d'écran a été refusé."));
        return;
    }
    if (m_step == Creating) {
        m_session = results.value(QStringLiteral("session_handle")).toString();
        m_step = Selecting;
        // 1 : écran, 2 : fenêtre ; curseur dessiné dans l'image (2).
        request(QStringLiteral("SelectSources"), {QVariant::fromValue(QDBusObjectPath(m_session))},
                {{QStringLiteral("types"), uint(m_source == QLatin1String("window") ? 2 : 1)},
                 {QStringLiteral("multiple"), false}, {QStringLiteral("cursor_mode"), uint(2)}});
    } else if (m_step == Selecting) {
        m_step = Starting;
        request(QStringLiteral("Start"), {QVariant::fromValue(QDBusObjectPath(m_session)), QString()}, {});
    } else if (m_step == Starting) {
        m_step = Idle;
        uint node = 0;
        QSize size;
        const QDBusArgument streams = results.value(QStringLiteral("streams")).value<QDBusArgument>();
        streams.beginArray();
        if (!streams.atEnd()) {
            QVariantMap props;
            streams.beginStructure();
            streams >> node >> props;
            streams.endStructure();
            const QDBusArgument s = props.value(QStringLiteral("size")).value<QDBusArgument>();
            int w = 0, h = 0;
            if (s.currentType() == QDBusArgument::StructureType) { s.beginStructure(); s >> w >> h; s.endStructure(); }
            size = QSize(w, h);
        }
        while (!streams.atEnd()) { QVariant skip; streams >> skip; }
        streams.endArray();
        if (!node) { fail(tr("Aucun écran à enregistrer.")); return; }
        auto msg = QDBusMessage::createMethodCall(kPortal, kPath, kCast, QStringLiteral("OpenPipeWireRemote"));
        msg.setArguments({QVariant::fromValue(QDBusObjectPath(m_session)), QVariantMap()});
        const QDBusMessage reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, 5000);
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) { fail(tr("Flux vidéo indisponible.")); return; }
        const int fd = ::dup(reply.arguments().constFirst().value<QDBusUnixFileDescriptor>().fileDescriptor());
        launch(node, size, fd);
    }
}

void Recorder::launch(uint node, const QSize &streamSize, int fd)
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
    if (dir.isEmpty())
        dir = QDir::homePath();
    QDir().mkpath(dir);
    m_output = dir + QLatin1Char('/') + tr("Enregistrement d'écran %1").arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH.mm.ss"))) + QStringLiteral(".webm");

    // Zone : coordonnées logiques de l'écran → pixels du flux.
    record::Crop crop;
    if (m_source == QLatin1String("zone") && m_zone.isValid() && streamSize.isValid()) {
        QSize logical = streamSize;
        for (QScreen *s : QGuiApplication::screens())
            if (s->name() == m_screen)
                logical = s->geometry().size();
        const double sx = double(streamSize.width()) / qMax(1, logical.width()), sy = double(streamSize.height()) / qMax(1, logical.height());
        crop = record::cropFor(streamSize, QRect(qRound(m_zone.x() * sx), qRound(m_zone.y() * sy), qRound(m_zone.width() * sx), qRound(m_zone.height() * sy)));
    }

    m_process = new QProcess(this);
    m_process->setProcessChannelMode(QProcess::ForwardedErrorChannel);
    // Le flux PipeWire du portail est transmis à GStreamer comme descripteur 3.
    m_process->setChildProcessModifier([fd] { ::dup2(fd, 3); });
    connect(m_process, &QProcess::finished, this, [this, fd](int code, QProcess::ExitStatus) {
        ::close(fd);
        m_process->deleteLater();
        m_process = nullptr;
        QDBusConnection::sessionBus().unregisterService(QStringLiteral("org.vinx.Recorder"));
        Q_EMIT activeChanged();
        if (QFileInfo(m_output).size() > 0) {
            notifyDone();
            Q_EMIT finished(m_output);
        } else {
            fail(code == 0 ? tr("Enregistrement vide.") : tr("L'enregistrement a échoué (GStreamer, greffon PipeWire ou VP8 manquant ?)."));
        }
    });
    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart)
            fail(tr("GStreamer (gst-launch-1.0) n'est pas installé."));
    });
    m_process->start(QStringLiteral("gst-launch-1.0"), record::gstArguments(node, crop, m_mic, m_desktop, m_output));
    m_started = QDateTime::currentDateTime();
    auto bus = QDBusConnection::sessionBus();
    bus.registerObject(QStringLiteral("/Recorder"), this, QDBusConnection::ExportScriptableSlots);
    bus.registerService(QStringLiteral("org.vinx.Recorder"));
    Q_EMIT activeChanged();
}

void Recorder::Stop()
{
    // SIGINT : gst-launch -e termine proprement le fichier (fin de flux, index WebM).
    if (m_process && m_process->processId() > 0)
        ::kill(pid_t(m_process->processId()), SIGINT);
}

void Recorder::fail(const QString &message)
{
    m_step = Idle;
    Q_EMIT failed(message);
}

void Recorder::notifyDone()
{
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"),
                                                      QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
    const qint64 secs = m_started.secsTo(QDateTime::currentDateTime());
    msg.setArguments({tr("Enregistrement de l'écran"), uint(0), QStringLiteral("org.vinx.screenshot"), tr("Vidéo enregistrée"),
                      tr("%1 · %2 min %3 s, dans Vidéos.").arg(QFileInfo(m_output).fileName()).arg(secs / 60).arg(secs % 60, 2, 10, QLatin1Char('0')),
                      QStringList(),
                      QVariantMap{{QStringLiteral("desktop-entry"), QStringLiteral("org.vinx.files")}}, 10000});
    QDBusConnection::sessionBus().call(msg, QDBus::Block, 3000);
}
