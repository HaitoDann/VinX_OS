#include <QtTest>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusObjectPath>

#include "tray.h"

// Zone de notification (ADR 0057), de bout en bout sur un bus D-Bus de test (dbus-run-session) :
// faux service de recensement (kded) et fausse application (KDE Connect).
class FakeWatcher : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierWatcher")
    Q_PROPERTY(QStringList RegisteredStatusNotifierItems READ items)
public:
    QStringList registered;
    QStringList hosts;
    QStringList items() const { return registered; }
public Q_SLOTS:
    void RegisterStatusNotifierHost(const QString &service) { hosts << service; }
Q_SIGNALS:
    void StatusNotifierItemRegistered(const QString &item);
    void StatusNotifierItemUnregistered(const QString &item);
};

class FakeItem : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierItem")
    Q_PROPERTY(QString Id READ id)
    Q_PROPERTY(QString Title READ title)
    Q_PROPERTY(QString Status READ status)
    Q_PROPERTY(QString IconName READ iconName)
    Q_PROPERTY(bool ItemIsMenu READ itemIsMenu)
public:
    QString status_ = QStringLiteral("Active");
    QPoint activated{-1, -1};
    QString id() const { return QStringLiteral("kdeconnect"); }
    QString title() const { return QStringLiteral("KDE Connect"); }
    QString status() const { return status_; }
    QString iconName() const { return QStringLiteral("kdeconnect"); }
    bool itemIsMenu() const { return false; }
public Q_SLOTS:
    void Activate(int x, int y) { activated = QPoint(x, y); }
};

class TestTray : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void endToEnd()
    {
        auto bus = QDBusConnection::sessionBus();
        if (!bus.isConnected())
            QSKIP("pas de bus de session (lancer avec dbus-run-session)");
        FakeWatcher watcher;
        FakeItem item;
        QVERIFY(bus.registerObject(QStringLiteral("/StatusNotifierItem"), &item, QDBusConnection::ExportAllContents));
        QVERIFY(bus.registerObject(QStringLiteral("/StatusNotifierWatcher"), &watcher, QDBusConnection::ExportAllContents));
        // Élément inscrit avant l'hôte, comme au démarrage de la session.
        watcher.registered << bus.baseService() + QStringLiteral("/StatusNotifierItem");
        QVERIFY(bus.registerService(QStringLiteral("org.kde.StatusNotifierWatcher")));

        qputenv("VINX_SHELL_PROCESS", "1");
        Tray tray;
        QTRY_COMPARE(tray.items().size(), 1);
        QTRY_VERIFY(!watcher.hosts.isEmpty());   // l'hôte s'est déclaré
        const QVariantMap e = tray.items().first().toMap();
        QCOMPARE(e.value(QStringLiteral("title")).toString(), QStringLiteral("KDE Connect"));
        QCOMPARE(e.value(QStringLiteral("iconSource")).toString(), QStringLiteral("image://theme/kdeconnect"));

        tray.activate(e.value(QStringLiteral("key")).toString(), 10, 20);
        QTRY_COMPARE(item.activated, QPoint(10, 20));

        // Élément passif : masqué ; puis retiré.
        item.status_ = QStringLiteral("Passive");
        QMetaObject::invokeMethod(&tray, "load", Q_ARG(QString, watcher.registered.first()));
        QTRY_COMPARE(tray.items().size(), 0);
        Q_EMIT watcher.StatusNotifierItemUnregistered(watcher.registered.first());
        bus.unregisterObject(QStringLiteral("/StatusNotifierWatcher"));
        bus.unregisterObject(QStringLiteral("/StatusNotifierItem"));
        QVERIFY(bus.unregisterService(QStringLiteral("org.kde.StatusNotifierWatcher")));
    }

    // Sans kded : VinX tient lui-même le recensement (ADR 0058) ; une application s'y inscrit.
    void ownWatcher()
    {
        auto bus = QDBusConnection::sessionBus();
        if (!bus.isConnected())
            QSKIP("pas de bus de session (lancer avec dbus-run-session)");
        qputenv("VINX_SHELL_PROCESS", "1");
        Tray tray;
        QTRY_VERIFY(bus.interface()->isServiceRegistered(QStringLiteral("org.kde.StatusNotifierWatcher")));
        FakeItem item;
        QVERIFY(bus.registerObject(QStringLiteral("/StatusNotifierItem"), &item, QDBusConnection::ExportAllContents));
        QDBusMessage reg = QDBusMessage::createMethodCall(QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("/StatusNotifierWatcher"),
                                                          QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("RegisterStatusNotifierItem"));
        reg.setArguments({QStringLiteral("/StatusNotifierItem")});
        bus.call(reg, QDBus::NoBlock);
        QTRY_COMPARE(tray.items().size(), 1);
        QCOMPARE(tray.items().first().toMap().value(QStringLiteral("title")).toString(), QStringLiteral("KDE Connect"));
    }
};

QTEST_MAIN(TestTray)
#include "tst_tray.moc"
