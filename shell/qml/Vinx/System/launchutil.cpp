#include "launchutil.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCall>
#include <QDBusVariant>
#include <QFileInfo>
#include <QList>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRandomGenerator>

namespace {

// Propriété d'unité systemd : (sv).
struct UnitProperty {
    QString name;
    QDBusVariant value;
};
// Unité auxiliaire : (sa(sv)) — toujours vide ici, mais exigée par la signature.
struct AuxUnit {
    QString name;
    QList<UnitProperty> properties;
};

QDBusArgument &operator<<(QDBusArgument &a, const UnitProperty &p)
{
    a.beginStructure();
    a << p.name << p.value;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, UnitProperty &p)
{
    a.beginStructure();
    a >> p.name >> p.value;
    a.endStructure();
    return a;
}
QDBusArgument &operator<<(QDBusArgument &a, const AuxUnit &u)
{
    a.beginStructure();
    a << u.name << u.properties;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, AuxUnit &u)
{
    a.beginStructure();
    a >> u.name >> u.properties;
    a.endStructure();
    return a;
}

} // namespace

Q_DECLARE_METATYPE(UnitProperty)
Q_DECLARE_METATYPE(AuxUnit)

QString vinxScopeName(const QString &program, const QString &suffix)
{
    QString base = QFileInfo(program).fileName();
    for (QChar &c : base) {
        const bool ok = (c >= QLatin1Char('a') && c <= QLatin1Char('z')) || (c >= QLatin1Char('A') && c <= QLatin1Char('Z'))
            || (c >= QLatin1Char('0') && c <= QLatin1Char('9')) || c == QLatin1Char('_') || c == QLatin1Char('.');
        if (!ok)
            c = QLatin1Char('_');   // « - » sépare les champs du nom (convention app-<lanceur>-<id>-<aléa>)
    }
    if (base.isEmpty())
        base = QStringLiteral("app");
    return QStringLiteral("app-vinx-%1-%2.scope").arg(base, suffix);
}

// Demande au gestionnaire systemd de l'utilisateur de placer le processus dans un scope à lui.
// Asynchrone et sans suite : en cas d'échec (pas de systemd utilisateur, tests), l'application tourne
// quand même, simplement dans le groupe du bureau comme avant.
static void moveToScope(const QString &program, qint64 pid)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || pid <= 0)
        return;
    static const bool registered = [] {
        qDBusRegisterMetaType<UnitProperty>();
        qDBusRegisterMetaType<QList<UnitProperty>>();
        qDBusRegisterMetaType<AuxUnit>();
        qDBusRegisterMetaType<QList<AuxUnit>>();
        return true;
    }();
    Q_UNUSED(registered);

    const QString suffix = QString::number(QRandomGenerator::global()->generate(), 16);
    const QList<UnitProperty> props{
        {QStringLiteral("PIDs"), QDBusVariant(QVariant::fromValue(QList<uint>{uint(pid)}))},
        {QStringLiteral("Slice"), QDBusVariant(QStringLiteral("app.slice"))},
        {QStringLiteral("CollectMode"), QDBusVariant(QStringLiteral("inactive-or-failed"))},
    };
    QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.systemd1"),
                                                    QStringLiteral("/org/freedesktop/systemd1"),
                                                    QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                    QStringLiteral("StartTransientUnit"));
    m << vinxScopeName(program, suffix) << QStringLiteral("fail")
      << QVariant::fromValue(props) << QVariant::fromValue(QList<AuxUnit>{});
    bus.asyncCall(m);
}

bool vinxStartDetached(const QString &program, const QStringList &arguments)
{
    QProcess p;
    p.setProgram(program);
    p.setArguments(arguments);
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.remove(QStringLiteral("VINX_SHELL_PROCESS"));
    p.setProcessEnvironment(env);
    qint64 pid = 0;
    if (!p.startDetached(&pid))
        return false;
    moveToScope(program, pid);
    return true;
}
