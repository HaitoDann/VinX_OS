#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QFile>
#include <QProcess>
#include <QTest>

#include "launchutil.h"

// Lancement des applications : chaque application dans son propre scope systemd, hors du groupe
// de vinx-shell.service (sinon le redémarrage du bureau fermait Firefox, le terminal…).
class TstLaunch : public QObject
{
    Q_OBJECT
private slots:
    void scopeName()
    {
        QCOMPARE(vinxScopeName(QStringLiteral("/usr/bin/firefox-esr"), QStringLiteral("1a2b")),
                 QStringLiteral("app-vinx-firefox_esr-1a2b.scope"));
        QCOMPARE(vinxScopeName(QStringLiteral("vinx-terminal"), QStringLiteral("ff")),
                 QStringLiteral("app-vinx-vinx_terminal-ff.scope"));
        QCOMPARE(vinxScopeName(QStringLiteral("org.gnome.Ça va"), QStringLiteral("0")),
                 QStringLiteral("app-vinx-org.gnome._a_va-0.scope"));
        QCOMPARE(vinxScopeName(QString(), QStringLiteral("0")), QStringLiteral("app-vinx-app-0.scope"));
    }

    // Sur une vraie session (systemd utilisateur joignable) : le processus lancé quitte notre groupe.
    void ownScope()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        if (!bus.isConnected() || !bus.interface()->isServiceRegistered(QStringLiteral("org.freedesktop.systemd1")))
            QSKIP("pas de gestionnaire systemd de l'utilisateur");
        const QString marker = QStringLiteral("41.%1").arg(QCoreApplication::applicationPid());
        QVERIFY(vinxStartDetached(QStringLiteral("sleep"), {marker}));
        QString cgroup;
        QTRY_VERIFY_WITH_TIMEOUT(([&] {
            QProcess pg;
            pg.start(QStringLiteral("pgrep"), {QStringLiteral("-f"), QStringLiteral("sleep ") + marker});
            pg.waitForFinished();
            const QByteArray pid = pg.readAllStandardOutput().trimmed();
            if (pid.isEmpty())
                return false;
            QFile f(QStringLiteral("/proc/%1/cgroup").arg(QString::fromLatin1(pid)));
            if (!f.open(QIODevice::ReadOnly))
                return false;
            cgroup = QString::fromUtf8(f.readAll());
            return cgroup.contains(QLatin1String("app-vinx-sleep-"));
        }()), 5000);
        QVERIFY(cgroup.contains(QLatin1String("/app.slice/")));
        QProcess::execute(QStringLiteral("pkill"), {QStringLiteral("-f"), QStringLiteral("sleep ") + marker});
    }
};

QTEST_GUILESS_MAIN(TstLaunch)
#include "tst_launch.moc"
