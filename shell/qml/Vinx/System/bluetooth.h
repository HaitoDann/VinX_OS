#pragma once

#include <QObject>
#include <functional>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Bluetooth via BlueZ (D-Bus système) : adaptateur principal, appareils, recherche, association et
// connexion (ADR 0056). L'association s'appuie sur l'agent Bluetooth de la session (bluedevil).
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

public:
    explicit Bluetooth(QObject *parent = nullptr);
    bool available() const { return m_available; }
    bool powered() const { return m_powered; }
    bool discovering() const { return m_discovering; }
    QVariantList devices() const { return m_devices; }
    QString busy() const { return m_busy; }
    void setPowered(bool on);

    Q_INVOKABLE void startDiscovery();
    Q_INVOKABLE void stopDiscovery();
    // Associe si besoin (puis « de confiance »), et connecte.
    Q_INVOKABLE void connectDevice(const QString &path);
    Q_INVOKABLE void disconnectDevice(const QString &path);
    Q_INVOKABLE void forgetDevice(const QString &path);

Q_SIGNALS:
    void changed();
    void devicesChanged();
    void failed(const QString &message);

private Q_SLOTS:
    void refresh();
    void refreshDevices();

private:
    void call(const QString &path, const QString &iface, const QString &method, const QVariantList &args,
              const std::function<void(bool, const QString &)> &done = {});
    bool m_available = false;
    bool m_powered = false;
    bool m_discovering = false;
    QVariantList m_devices;
    QString m_busy;
    QTimer m_poll;
};
