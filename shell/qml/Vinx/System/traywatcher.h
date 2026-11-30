#pragma once

#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QObject>
#include <QStringList>

// Service de recensement de la zone de notification (org.kde.StatusNotifierWatcher), repris par
// vinx-shell (ADR 0058, étape 3 de l'ADR 0051) à la place du module kded « statusnotifierwatcher ».
// Les applications s'y inscrivent ; l'hôte (Tray) lit la liste et suit les signaux.
class TrayWatcher : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierWatcher")
    Q_PROPERTY(QStringList RegisteredStatusNotifierItems READ registeredItems)
    Q_PROPERTY(bool IsStatusNotifierHostRegistered READ hostRegistered)
    Q_PROPERTY(int ProtocolVersion READ protocolVersion)

public:
    explicit TrayWatcher(QObject *parent = nullptr)
        : QObject(parent)
        , m_owners(QString(), QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForUnregistration)
    {
        connect(&m_owners, &QDBusServiceWatcher::serviceUnregistered, this, &TrayWatcher::ownerGone);
    }
    // Publie le service ; faux si un autre (kded) le tient déjà.
    bool publish()
    {
        auto bus = QDBusConnection::sessionBus();
        return bus.registerObject(QStringLiteral("/StatusNotifierWatcher"), this,
                                  QDBusConnection::ExportScriptableContents | QDBusConnection::ExportAllProperties)
            && bus.registerService(QStringLiteral("org.kde.StatusNotifierWatcher"));
    }
    QStringList registeredItems() const { return m_items; }
    bool hostRegistered() const { return true; }
    int protocolVersion() const { return 0; }

public Q_SLOTS:
    // « service » : nom sur le bus, ou chemin d'objet (alors service = l'appelant).
    Q_SCRIPTABLE void RegisterStatusNotifierItem(const QString &service)
    {
        const QString sender = calledFromDBus() ? message().service() : QString();
        QString owner = service, path = QStringLiteral("/StatusNotifierItem");
        if (service.startsWith(QLatin1Char('/'))) {
            owner = sender;
            path = service;
        }
        const QString item = owner + path;
        if (owner.isEmpty() || m_items.contains(item))
            return;
        m_items.append(item);
        m_owners.addWatchedService(owner);
        Q_EMIT StatusNotifierItemRegistered(item);
    }
    Q_SCRIPTABLE void RegisterStatusNotifierHost(const QString &) { Q_EMIT StatusNotifierHostRegistered(); }

Q_SIGNALS:
    Q_SCRIPTABLE void StatusNotifierItemRegistered(const QString &item);
    Q_SCRIPTABLE void StatusNotifierItemUnregistered(const QString &item);
    Q_SCRIPTABLE void StatusNotifierHostRegistered();

private:
    void ownerGone(const QString &owner)
    {
        for (const QString &item : QStringList(m_items))
            if (item.startsWith(owner + QLatin1Char('/'))) {
                m_items.removeAll(item);
                Q_EMIT StatusNotifierItemUnregistered(item);
            }
        m_owners.removeWatchedService(owner);
    }
    QStringList m_items;
    QDBusServiceWatcher m_owners;
};
