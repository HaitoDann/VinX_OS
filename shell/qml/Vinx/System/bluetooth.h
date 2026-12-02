#pragma once

#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QObject>
#include <QVariantMap>
#include <functional>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Bluetooth via BlueZ (D-Bus système) : adaptateur principal, appareils, recherche, association et
// connexion (ADR 0056). Dans le processus vinx-shell, il est aussi l'agent d'association de la session
// (org.bluez.Agent1, ADR 0062) à la place de bluedevil : codes à confirmer, à taper ou à saisir.
class BluetoothAgent;
class Bluetooth : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(bool powered READ powered WRITE setPowered NOTIFY changed)
    Q_PROPERTY(bool discovering READ discovering NOTIFY changed)
    // [{ path, name, address, icon, kind, paired, connected, trusted }]
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    // Chemin de l'appareil en cours d'association ou de connexion ("" sinon).
    Q_PROPERTY(QString busy READ busy NOTIFY changed)
    // Demande d'association en cours ({} sinon) : { type, device, name, kind, code, entered }
    //   type : « confirm » (code identique sur les deux appareils ?), « display » (code à taper sur
    //   l'appareil, entered = chiffres déjà tapés), « passkey » (code affiché par l'appareil, à saisir),
    //   « authorize » (un appareil demande à s'associer), « service » (un appareil demande à se connecter).
    Q_PROPERTY(QVariantMap request READ request NOTIFY requestChanged)
    Q_PROPERTY(bool agentRegistered READ agentRegistered NOTIFY changed)

public:
    explicit Bluetooth(QObject *parent = nullptr);
    bool available() const { return m_available; }
    bool powered() const { return m_powered; }
    bool discovering() const { return m_discovering; }
    QVariantList devices() const { return m_devices; }
    QString busy() const { return m_busy; }
    QVariantMap request() const { return m_request; }
    bool agentRegistered() const { return m_agentRegistered; }
    void setPowered(bool on);

    Q_INVOKABLE void startDiscovery();
    Q_INVOKABLE void stopDiscovery();
    // Associe si besoin (puis « de confiance »), et connecte.
    Q_INVOKABLE void connectDevice(const QString &path);
    Q_INVOKABLE void disconnectDevice(const QString &path);
    Q_INVOKABLE void forgetDevice(const QString &path);
    // Réponse à la demande en cours. value : code saisi (« passkey ») ; always : appareil de confiance
    // (« service », il ne redemandera plus).
    Q_INVOKABLE void answerRequest(bool accept, const QString &value = QString(), bool always = false);

Q_SIGNALS:
    void changed();
    void devicesChanged();
    void failed(const QString &message);
    void requestChanged();

private Q_SLOTS:
    void refresh();
    void refreshDevices();

private:
    friend class BluetoothAgent;
    void registerAgent();
    // Agent : nouvelle demande (msg : réponse différée attendue par BlueZ, sinon vide).
    void beginRequest(const QString &type, const QDBusObjectPath &device, const QString &code, const QDBusMessage &msg);
    void endRequest(const QString &device = QString());
    QVariantMap deviceInfo(const QString &path) const;
    void call(const QString &path, const QString &iface, const QString &method, const QVariantList &args,
              const std::function<void(bool, const QString &)> &done = {});
    bool m_available = false;
    bool m_powered = false;
    bool m_discovering = false;
    QVariantList m_devices;
    QString m_busy;
    QTimer m_poll;
    QVariantMap m_request;
    QDBusMessage m_pending;            // réponse attendue par BlueZ pour la demande en cours
    QString m_justPaired;              // appareil associé à l'instant : ses services sont acceptés d'office
    bool m_agentRegistered = false;
    BluetoothAgent *m_agent = nullptr;
};

// org.bluez.Agent1, publié sur le bus système par vinx-shell (ADR 0062). BlueZ l'appelle pendant une
// association ; les réponses qui attendent l'utilisateur sont différées (setDelayedReply).
class BluetoothAgent : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.bluez.Agent1")
public:
    explicit BluetoothAgent(Bluetooth *owner) : QObject(owner), m_bt(owner) {}
public Q_SLOTS:
    void Release();
    QString RequestPinCode(const QDBusObjectPath &device, const QDBusMessage &msg);
    void DisplayPinCode(const QDBusObjectPath &device, const QString &pincode);
    uint RequestPasskey(const QDBusObjectPath &device, const QDBusMessage &msg);
    void DisplayPasskey(const QDBusObjectPath &device, uint passkey, ushort entered);
    void RequestConfirmation(const QDBusObjectPath &device, uint passkey, const QDBusMessage &msg);
    void RequestAuthorization(const QDBusObjectPath &device, const QDBusMessage &msg);
    void AuthorizeService(const QDBusObjectPath &device, const QString &uuid, const QDBusMessage &msg);
    void Cancel();
private:
    Bluetooth *m_bt;
};
