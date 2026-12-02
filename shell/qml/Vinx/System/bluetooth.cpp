#include "bluetooth.h"
#include "btparse.h"
#include "dbusutil.h"

#include <QDBusArgument>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QRandomGenerator>

namespace {
const QString kService = QStringLiteral("org.bluez");
const QString kPath = QStringLiteral("/org/bluez/hci0");
const QString kIface = QStringLiteral("org.bluez.Adapter1");
const QString kDevice = QStringLiteral("org.bluez.Device1");
const QString kAgentPath = QStringLiteral("/org/vinx/BluetoothAgent");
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
        // Demande d'association d'exemple (captures) : confirm, display, passkey, authorize, service.
        const QString demo = qEnvironmentVariable("VINX_BLUETOOTH_DEMO_REQUEST");
        if (!demo.isEmpty()) {
            const bool keyboard = demo == QLatin1String("display");
            m_request = {{QStringLiteral("type"), demo}, {QStringLiteral("device"), QStringLiteral("/org/bluez/hci0/dev_demo")},
                         {QStringLiteral("name"), keyboard ? QStringLiteral("Clavier K380") : QStringLiteral("Pixel 7")},
                         {QStringLiteral("kind"), keyboard ? QStringLiteral("input") : QStringLiteral("phone")},
                         {QStringLiteral("code"), QStringLiteral("482915")}, {QStringLiteral("entered"), keyboard ? 2 : 0}};
        }
        return;
    }
    // Agent d'association de la session (ADR 0062) : seulement dans vinx-shell, réenregistré si BlueZ redémarre.
    if (qEnvironmentVariableIntValue("VINX_SHELL_PROCESS") == 1 && bus.isConnected()) {
        m_agent = new BluetoothAgent(this);
        if (bus.registerObject(kAgentPath, m_agent, QDBusConnection::ExportAllSlots)) {
            auto *watch = new QDBusServiceWatcher(kService, bus, QDBusServiceWatcher::WatchForRegistration, this);
            connect(watch, &QDBusServiceWatcher::serviceRegistered, this, &Bluetooth::registerAgent);
            registerAgent();
        }
    }
    refresh();
    refreshDevices();
}

void Bluetooth::registerAgent()
{
    // « KeyboardDisplay » : VinX sait afficher un code et en faire saisir un (association sécurisée).
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, QStringLiteral("/org/bluez"), QStringLiteral("org.bluez.AgentManager1"),
                                                      QStringLiteral("RegisterAgent"));
    msg.setArguments({QVariant::fromValue(QDBusObjectPath(kAgentPath)), QStringLiteral("KeyboardDisplay")});
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(msg, 5000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        QDBusPendingReply<> reply = *w;
        w->deleteLater();
        if (reply.isError() && reply.error().name() != QLatin1String("org.bluez.Error.AlreadyExists")) {
            qWarning("vinx-shell : agent Bluetooth non enregistré : %s", qPrintable(reply.error().message()));
            return;
        }
        // Agent par défaut : c'est lui qui répond aussi aux appareils qui demandent à s'associer.
        call(QStringLiteral("/org/bluez"), QStringLiteral("org.bluez.AgentManager1"), QStringLiteral("RequestDefaultAgent"),
             {QVariant::fromValue(QDBusObjectPath(kAgentPath))}, [this](bool ok, const QString &err) {
                 m_agentRegistered = ok;
                 if (!ok)
                     qWarning("vinx-shell : agent Bluetooth non choisi par défaut : %s", qPrintable(err));
                 Q_EMIT changed();
             });
    });
}

QVariantMap Bluetooth::deviceInfo(const QString &path) const
{
    for (const QVariant &v : m_devices)
        if (v.toMap().value(QStringLiteral("path")).toString() == path)
            return v.toMap();
    // Appareil inconnu de la liste (il demande à s'associer) : lecture directe.
    const QVariantMap d = VinxDBus::getAll(QDBusConnection::systemBus(), kService, path, kDevice);
    QString name = d.value(QStringLiteral("Alias")).toString();
    if (name.isEmpty())
        name = d.value(QStringLiteral("Address")).toString();
    return {{QStringLiteral("path"), path}, {QStringLiteral("name"), name},
            {QStringLiteral("kind"), btparse::kind(d.value(QStringLiteral("Icon")).toString())},
            {QStringLiteral("icon"), d.value(QStringLiteral("Icon")).toString()}, {QStringLiteral("paired"), d.value(QStringLiteral("Paired")).toBool()}};
}

void Bluetooth::beginRequest(const QString &type, const QDBusObjectPath &device, const QString &code, const QDBusMessage &msg)
{
    // Une seule demande à la fois : la précédente est annulée.
    if (m_pending.type() == QDBusMessage::MethodCallMessage)
        QDBusConnection::systemBus().send(m_pending.createErrorReply(QStringLiteral("org.bluez.Error.Canceled"), QStringLiteral("Remplacée")));
    m_pending = msg;
    const QVariantMap info = deviceInfo(device.path());
    m_request = {{QStringLiteral("type"), type}, {QStringLiteral("device"), device.path()},
                 {QStringLiteral("name"), info.value(QStringLiteral("name"))}, {QStringLiteral("kind"), info.value(QStringLiteral("kind"))},
                 {QStringLiteral("code"), code}, {QStringLiteral("entered"), 0}};
    // Association en cours : l'état de l'appareil (associé) ferme la demande « display ».
    m_poll.start();
    Q_EMIT requestChanged();
}

void Bluetooth::endRequest(const QString &device)
{
    if (m_request.isEmpty() || (!device.isEmpty() && m_request.value(QStringLiteral("device")).toString() != device))
        return;
    m_pending = QDBusMessage();
    m_request.clear();
    Q_EMIT requestChanged();
}

void Bluetooth::answerRequest(bool accept, const QString &value, bool always)
{
    if (m_request.isEmpty())
        return;
    const QString type = m_request.value(QStringLiteral("type")).toString();
    const QString device = m_request.value(QStringLiteral("device")).toString();
    QDBusMessage pending = m_pending;
    m_pending = QDBusMessage();
    m_request.clear();
    Q_EMIT requestChanged();
    auto bus = QDBusConnection::systemBus();
    if (type == QLatin1String("display")) {
        // Code à taper sur l'appareil : refuser = abandonner l'association.
        if (!accept)
            call(device, kDevice, QStringLiteral("CancelPairing"), {});
        return;
    }
    if (pending.type() != QDBusMessage::MethodCallMessage)
        return;
    if (!accept) {
        bus.send(pending.createErrorReply(QStringLiteral("org.bluez.Error.Rejected"), QStringLiteral("Refusé par l'utilisateur")));
        return;
    }
    if (type == QLatin1String("passkey")) {
        bool ok = false;
        const uint key = QString(value).remove(QLatin1Char(' ')).toUInt(&ok);
        if (!ok || key > 999999) {
            bus.send(pending.createErrorReply(QStringLiteral("org.bluez.Error.Rejected"), QStringLiteral("Code invalide")));
            return;
        }
        bus.send(pending.createReply(QVariant::fromValue(key)));
        return;
    }
    if (type == QLatin1String("confirm") || type == QLatin1String("authorize"))
        m_justPaired = device;
    if (always || type == QLatin1String("authorize"))
        VinxDBus::set(bus, kService, device, kDevice, QStringLiteral("Trusted"), true);
    bus.send(pending.createReply());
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
        // Code tapé sur le clavier : la demande se ferme quand l'appareil est associé.
        if (m_request.value(QStringLiteral("type")).toString() == QLatin1String("display")) {
            const QString dev = m_request.value(QStringLiteral("device")).toString();
            for (const QVariant &v : std::as_const(m_devices))
                if (v.toMap().value(QStringLiteral("path")).toString() == dev && v.toMap().value(QStringLiteral("paired")).toBool())
                    endRequest(dev);
        }
        if (!m_discovering && m_busy.isEmpty() && m_request.isEmpty())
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
        endRequest(path);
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

// --- Agent org.bluez.Agent1 (ADR 0062) ---

void BluetoothAgent::Release()
{
    m_bt->m_agentRegistered = false;
    m_bt->endRequest();
    Q_EMIT m_bt->changed();
}

QString BluetoothAgent::RequestPinCode(const QDBusObjectPath &device, const QDBusMessage &)
{
    // Appareil d'avant Bluetooth 2.1 : code fixe « 0000 », ou code aléatoire à taper sur un clavier.
    const QVariantMap info = m_bt->deviceInfo(device.path());
    const btparse::LegacyPin pin = btparse::legacyPin(info.value(QStringLiteral("icon")).toString(), QRandomGenerator::global()->generate());
    if (pin.show)
        m_bt->beginRequest(QStringLiteral("display"), device, pin.code, QDBusMessage());
    return pin.code;
}

void BluetoothAgent::DisplayPinCode(const QDBusObjectPath &device, const QString &pincode)
{
    m_bt->beginRequest(QStringLiteral("display"), device, pincode, QDBusMessage());
}

uint BluetoothAgent::RequestPasskey(const QDBusObjectPath &device, const QDBusMessage &msg)
{
    msg.setDelayedReply(true);
    m_bt->beginRequest(QStringLiteral("passkey"), device, QString(), msg);
    return 0;
}

void BluetoothAgent::DisplayPasskey(const QDBusObjectPath &device, uint passkey, ushort entered)
{
    // Appelé à chaque chiffre tapé sur le clavier : on met seulement à jour la progression.
    if (m_bt->m_request.value(QStringLiteral("type")).toString() == QLatin1String("display")
        && m_bt->m_request.value(QStringLiteral("device")).toString() == device.path()) {
        m_bt->m_request.insert(QStringLiteral("entered"), int(entered));
        Q_EMIT m_bt->requestChanged();
        return;
    }
    m_bt->beginRequest(QStringLiteral("display"), device, btparse::passkey(passkey), QDBusMessage());
}

void BluetoothAgent::RequestConfirmation(const QDBusObjectPath &device, uint passkey, const QDBusMessage &msg)
{
    msg.setDelayedReply(true);
    m_bt->beginRequest(QStringLiteral("confirm"), device, btparse::passkey(passkey), msg);
}

void BluetoothAgent::RequestAuthorization(const QDBusObjectPath &device, const QDBusMessage &msg)
{
    msg.setDelayedReply(true);
    m_bt->beginRequest(QStringLiteral("authorize"), device, QString(), msg);
}

void BluetoothAgent::AuthorizeService(const QDBusObjectPath &device, const QString &, const QDBusMessage &msg)
{
    // Appareil qu'on vient d'associer (code confirmé) : ses services (son, contacts…) sont acceptés,
    // et il devient de confiance pour ne plus redemander.
    if (device.path() == m_bt->m_justPaired) {
        VinxDBus::set(QDBusConnection::systemBus(), kService, device.path(), kDevice, QStringLiteral("Trusted"), true);
        return;
    }
    msg.setDelayedReply(true);
    m_bt->beginRequest(QStringLiteral("service"), device, QString(), msg);
}

void BluetoothAgent::Cancel()
{
    // BlueZ abandonne la demande (délai dépassé, appareil éteint) : rien à répondre.
    m_bt->endRequest();
}
