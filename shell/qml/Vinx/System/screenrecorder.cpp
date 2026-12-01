#include "screenrecorder.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusReply>

namespace {
const QString kService = QStringLiteral("org.vinx.Recorder");
}

ScreenRecorder::ScreenRecorder(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;
    m_watcher.setConnection(bus);
    m_watcher.addWatchedService(kService);
    connect(&m_watcher, &QDBusServiceWatcher::serviceRegistered, this, &ScreenRecorder::refresh);
    connect(&m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, &ScreenRecorder::refresh);
    refresh();
}

void ScreenRecorder::refresh()
{
    auto bus = QDBusConnection::sessionBus();
    const bool on = bus.interface() && bus.interface()->isServiceRegistered(kService);
    QDateTime started;
    if (on) {
        const QDBusReply<qlonglong> r = bus.call(QDBusMessage::createMethodCall(kService, QStringLiteral("/Recorder"), kService, QStringLiteral("StartedAt")), QDBus::Block, 2000);
        started = r.isValid() ? QDateTime::fromMSecsSinceEpoch(r.value()) : QDateTime::currentDateTime();
    }
    m_active = on;
    m_started = started;
    Q_EMIT changed();
}

void ScreenRecorder::stop() const
{
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(kService, QStringLiteral("/Recorder"), kService, QStringLiteral("Stop")));
}

void ScreenRecorder::preview(bool on)
{
    m_active = on;
    m_started = QDateTime::currentDateTime().addSecs(-42);
    Q_EMIT changed();
}
