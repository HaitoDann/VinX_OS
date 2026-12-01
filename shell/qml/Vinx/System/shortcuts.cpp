#include "shortcuts.h"
#include "desktopentry.h"
#include "shortcutdefs.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusMetaType>
#include <QDir>
#include <QFile>
#include <QSettings>
#include <QStandardPaths>

namespace {
// kglobalaccel transmet un raccourci comme une structure contenant la liste des touches (« (ai) »).
struct KeyList { QList<int> keys; };
QDBusArgument &operator<<(QDBusArgument &arg, const KeyList &k)
{
    arg.beginStructure();
    arg.beginArray(qMetaTypeId<int>());
    for (int v : k.keys)
        arg << v;
    arg.endArray();
    arg.endStructure();
    return arg;
}
const QDBusArgument &operator>>(const QDBusArgument &arg, KeyList &k)
{
    arg.beginStructure();
    arg.beginArray();
    while (!arg.atEnd()) { int v; arg >> v; k.keys << v; }
    arg.endArray();
    arg.endStructure();
    return arg;
}
} // namespace
Q_DECLARE_METATYPE(KeyList)

namespace {
QSettings &settings()
{
    static QSettings s(QSettings::IniFormat, QSettings::UserScope, QStringLiteral("vinx"), QStringLiteral("shell"));
    return s;
}
QString appsDir() { return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/applications"); }

struct Custom { QString id, name, command, keys; };
QList<Custom> customs()
{
    QList<Custom> out;
    const QDir d(appsDir());
    for (const QString &f : d.entryList({QStringLiteral("vinx-shortcut-*.desktop")}, QDir::Files, QDir::Name)) {
        QFile file(d.filePath(f));
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QByteArray data = file.readAll();
        QString keys;
        for (const QByteArray &line : data.split('\n'))
            if (line.startsWith("X-VinX-Shortcut="))
                keys = QString::fromUtf8(line.mid(16)).trimmed();
        const DesktopEntry e = parseDesktopEntry(data);
        out << Custom{f, e.name, e.exec, keys};
    }
    return out;
}
} // namespace

QVariantList Shortcuts::list() const
{
    settings().sync();
    QVariantList out;
    for (const shortcuts::Def &d : shortcuts::defs()) {
        const QString def = QString::fromLatin1(d.keys);
        out.append(QVariantMap{{QStringLiteral("id"), QString::fromLatin1(d.id)},
                               {QStringLiteral("section"), QCoreApplication::translate("Shortcuts", d.section)},
                               {QStringLiteral("label"), QCoreApplication::translate("Shortcuts", d.label)},
                               {QStringLiteral("keys"), settings().value(QStringLiteral("shortcuts/") + QLatin1String(d.id), def).toString()},
                               {QStringLiteral("defaultKeys"), def}, {QStringLiteral("custom"), false}});
    }
    for (const Custom &c : customs())
        out.append(QVariantMap{{QStringLiteral("id"), c.id}, {QStringLiteral("section"), tr("Mes raccourcis")},
                               {QStringLiteral("label"), c.name}, {QStringLiteral("keys"), c.keys},
                               {QStringLiteral("defaultKeys"), QString()}, {QStringLiteral("custom"), true},
                               {QStringLiteral("command"), c.command}});
    return out;
}

QString Shortcuts::fromKey(int key, int modifiers) const { return shortcuts::fromKey(key, modifiers); }

QString Shortcuts::conflict(const QString &id, const QString &keys) const
{
    if (keys.isEmpty())
        return {};
    if (shortcuts::reserved().contains(keys))
        return tr("un raccourci du système");
    for (const QVariant &v : list()) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("id")).toString() != id && m.value(QStringLiteral("keys")).toString().split(QLatin1Char('\t')).contains(keys))
            return m.value(QStringLiteral("label")).toString();
    }
    return {};
}

void Shortcuts::apply(const QString &component, const QString &action, const QString &label, const QString &keys) const
{
    qDBusRegisterMetaType<KeyList>();
    qDBusRegisterMetaType<QList<KeyList>>();
    QList<KeyList> list;
    for (const QString &k : keys.split(QLatin1Char('\t'), Qt::SkipEmptyParts)) {
        const QKeySequence seq = QKeySequence::fromString(k, QKeySequence::PortableText);
        if (!seq.isEmpty())
            list << KeyList{{seq[0].toCombined()}};
    }
    auto msg = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/kglobalaccel"),
                                              QStringLiteral("org.kde.KGlobalAccel"), QStringLiteral("setForeignShortcutKeys"));
    msg << QStringList{component, action, QString(), label} << QVariant::fromValue(list);
    QDBusConnection::sessionBus().asyncCall(msg);
}

void Shortcuts::set(const QString &id, const QString &keys)
{
    if (const shortcuts::Def *d = shortcuts::find(id)) {
        settings().setValue(QStringLiteral("shortcuts/") + id, keys.isEmpty() ? QStringLiteral("none") : keys);
        settings().sync();
        apply(QString::fromLatin1(d->component), QString::fromLatin1(d->action), QCoreApplication::translate("Shortcuts", d->label), keys);
    } else if (id.startsWith(QLatin1String("vinx-shortcut-"))) {
        QFile f(appsDir() + QLatin1Char('/') + id);
        if (!f.open(QIODevice::ReadOnly))
            return;
        QStringList lines = QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'));
        f.close();
        for (QString &l : lines)
            if (l.startsWith(QLatin1String("X-VinX-Shortcut=")) || l.startsWith(QLatin1String("X-KDE-Shortcuts=")))
                l = l.section(QLatin1Char('='), 0, 0) + QLatin1Char('=') + keys;
        if (f.open(QIODevice::WriteOnly))
            f.write(lines.join(QLatin1Char('\n')).toUtf8());
        apply(id, QStringLiteral("_launch"), QString(), keys);
    }
    bump();
}

void Shortcuts::reset(const QString &id)
{
    if (const shortcuts::Def *d = shortcuts::find(id)) {
        settings().remove(QStringLiteral("shortcuts/") + id);
        settings().sync();
        apply(QString::fromLatin1(d->component), QString::fromLatin1(d->action), QCoreApplication::translate("Shortcuts", d->label),
              QString::fromLatin1(d->keys));
        bump();
    }
}

void Shortcuts::resetAll()
{
    for (const shortcuts::Def &d : shortcuts::defs())
        if (settings().contains(QStringLiteral("shortcuts/") + QLatin1String(d.id)))
            reset(QString::fromLatin1(d.id));
}

QString Shortcuts::addCustom(const QString &name, const QString &command, const QString &keys)
{
    if (name.trimmed().isEmpty() || command.trimmed().isEmpty() || keys.isEmpty())
        return {};
    QDir().mkpath(appsDir());
    int n = 1;
    while (QFile::exists(appsDir() + QStringLiteral("/vinx-shortcut-%1.desktop").arg(n)))
        ++n;
    const QString id = QStringLiteral("vinx-shortcut-%1.desktop").arg(n);
    QFile f(appsDir() + QLatin1Char('/') + id);
    if (!f.open(QIODevice::WriteOnly))
        return {};
    // Le nom et la commande ne peuvent pas contenir de retour à la ligne (fichier .desktop).
    const QString cleanName = name.simplified(), cleanCmd = command.simplified();
    f.write(QStringLiteral("[Desktop Entry]\nType=Application\nName=%1\nExec=%2\nNoDisplay=true\nX-KDE-Shortcuts=%3\nX-VinX-Shortcut=%3\n")
                .arg(cleanName, cleanCmd, keys).toUtf8());
    f.close();
    apply(id, QStringLiteral("_launch"), cleanName, keys);
    bump();
    return id;
}

void Shortcuts::removeCustom(const QString &id)
{
    if (!id.startsWith(QLatin1String("vinx-shortcut-")) || id.contains(QLatin1Char('/')))
        return;
    apply(id, QStringLiteral("_launch"), QString(), QString());
    QFile::remove(appsDir() + QLatin1Char('/') + id);
    bump();
}
