#include "bluetooth.h"
#include "btparse.h"
#include "dbusutil.h"

#include <QDBusArgument>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>

namespace {
const QString kService = QStringLiteral("org.bluez");
const QString kPath = QStringLiteral("/org/bluez/hci0");
const QString kIface = QStringLiteral("org.bluez.Adapter1");
const QString kDevice = QStringLiteral("org.bluez.Device1");
}

Bluetooth::Bluetooth(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<QMap<QString, QVariantMap>>();
    qDBusRegisterMetaType<BlueZObjects>();
    auto bus = QDBusConnection::systemBus();
    bus.connect(kService, kPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"), this, SLOT(refresh()));
    // Appareils trouvés, perdus ou modifiés (connexion, association).
    bus.connect(kService, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesAdded"), this, SLOT(refreshDevices()));
    bus.connect(kService, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesRemoved"), this, SLOT(refreshDevices()));
    // Changements d'état des appareils : relecture régulière tant que la liste est affichée ou cherche.
    m_poll.setInterval(2000);
    connect(&m_poll, &QTimer::timeout, this, &Bluetooth::refreshDevices);
    // Captures et maquettes : appareils d'exemple, sans BlueZ.
    if (qEnvironmentVariableIntValue("VINX_BLUETOOTH_DEMO") == 1) {
        m_available = m_powered = m_discovering = true;
        auto dev = [](const char *name, const char *kind, bool paired, bool connected) {
            return QVariantMap{{QStringLiteral("path"), QStringLiteral("/org/bluez/hci0/dev_") + QString::fromUtf8(name).left(4)},
                               {QStringLiteral("name"), QString::fromUtf8(name)}, {QStringLiteral("kind"), QString::fromLatin1(kind)},
                               {QStringLiteral("paired"), paired}, {QStringLiteral("connected"), connected}};
        };
        m_devices = {dev("Casque WH-1000XM4", "audio", true, true), dev("MX Master 3", "input", true, false),
                     dev("JBL Flip 5", "audio", false, false), dev("Pixel 7", "phone", false, false)};
        return;
    }
    refresh();
    refreshDevices();
}

void Bluetooth::refresh()
{
    const QVariantMap p = VinxDBus::getAll(QDBusConnection::systemBus(), kService, kPath, kIface);
    m_available = !p.isEmpty();
    m_powered = p.value(QStringLiteral("Powered")).toBool();
    m_discovering = p.value(QStringLiteral("Discovering")).toBool();
    if (m_discovering && !m_poll.isActive())
        m_poll.start();
    Q_EMIT changed();
}

void Bluetooth::refreshDevices()
{
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                                                      QStringLiteral("GetManagedObjects"));
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(msg, 3000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        QDBusPendingReply<BlueZObjects> reply = *w;
        w->deleteLater();
        if (reply.isError())
            return;
        QVariantList list = btparse::devices(reply.value());
        for (QVariant &v : list) {
            QVariantMap m = v.toMap();
            m.insert(QStringLiteral("kind"), btparse::kind(m.value(QStringLiteral("icon")).toString()));
            v = m;
        }
        if (list != m_devices) {
            m_devices = list;
            Q_EMIT devicesChanged();
        }
        if (!m_discovering && m_busy.isEmpty())
            m_poll.stop();
    });
}

void Bluetooth::call(const QString &path, const QString &iface, const QString &method, const QVariantList &args,
                     const std::function<void(bool, const QString &)> &done)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, path, iface, method);
    msg.setArguments(args);
    // Association : jusqu'à une minute (code à confirmer sur l'appareil).
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(msg, 60000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [w, done] {
        QDBusPendingReply<> reply = *w;
        w->deleteLater();
        if (done)
            done(!reply.isError() || reply.error().name() == QLatin1String("org.bluez.Error.AlreadyExists"),
                 reply.isError() ? reply.error().message() : QString());
    });
}

void Bluetooth::setPowered(bool on)
{
    VinxDBus::set(QDBusConnection::systemBus(), kService, kPath, kIface, QStringLiteral("Powered"), on);
    refresh();
}

void Bluetooth::startDiscovery()
{
    if (!m_powered)
        setPowered(true);
    call(kPath, kIface, QStringLiteral("StartDiscovery"), {});
    m_poll.start();
    refreshDevices();
}

void Bluetooth::stopDiscovery()
{
    call(kPath, kIface, QStringLiteral("StopDiscovery"), {});
}

void Bluetooth::connectDevice(const QString &path)
{
    if (!m_busy.isEmpty())
        return;
    bool paired = false;
    for (const QVariant &v : std::as_const(m_devices))
        if (v.toMap().value(QStringLiteral("path")).toString() == path)
            paired = v.toMap().value(QStringLiteral("paired")).toBool();
    m_busy = path;
    m_poll.start();
    Q_EMIT changed();
    // La recherche ralentit l'association : on l'arrête d'abord.
    if (m_discovering)
        stopDiscovery();
    auto connectNow = [this, path] {
        call(path, kDevice, QStringLiteral("Connect"), {}, [this](bool ok, const QString &) {
            m_busy.clear();
            Q_EMIT changed();
            if (!ok)
                Q_EMIT failed(tr("Connexion impossible : vérifiez que l'appareil est allumé et à proximité."));
            refreshDevices();
        });
    };
    if (paired) {
        connectNow();
        return;
    }
    call(path, kDevice, QStringLiteral("Pair"), {}, [this, path, connectNow](bool ok, const QString &) {
        if (!ok) {
            m_busy.clear();
            Q_EMIT changed();
            Q_EMIT failed(tr("Association impossible : mettez l'appareil en mode d'association (souvent un appui long sur son bouton), puis réessayez."));
            return;
        }
        // De confiance : il se reconnectera seul à l'avenir.
        VinxDBus::set(QDBusConnection::systemBus(), kService, path, kDevice, QStringLiteral("Trusted"), true);
        connectNow();
    });
}

void Bluetooth::disconnectDevice(const QString &path)
{
    call(path, kDevice, QStringLiteral("Disconnect"), {}, [this](bool, const QString &) { refreshDevices(); });
}

void Bluetooth::forgetDevice(const QString &path)
{
    call(kPath, kIface, QStringLiteral("RemoveDevice"), {QVariant::fromValue(QDBusObjectPath(path))},
         [this](bool, const QString &) { refreshDevices(); });
}
