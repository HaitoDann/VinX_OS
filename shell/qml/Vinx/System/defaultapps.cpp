#include "defaultapps.h"
#include "desktopentry.h"
#include "launchutil.h"
#include "mimeapps.h"

#include <QDir>
#include <QFile>
#include <QMimeDatabase>
#include <QSaveFile>
#include <QStandardPaths>

namespace {

struct App { QString id; DesktopEntry e; };

QStringList dataDirs()
{
    QStringList dirs{QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)};
    for (const QString &d : qEnvironmentVariable("XDG_DATA_DIRS", QStringLiteral("/usr/local/share:/usr/share")).split(QLatin1Char(':'), Qt::SkipEmptyParts))
        if (!dirs.contains(d))
            dirs << d;
    return dirs;
}

// Applications installées (le premier dossier l'emporte ; « Hidden=true » masque l'entrée système).
QList<App> installed()
{
    QList<App> out;
    QStringList seen;
    for (const QString &d : dataDirs()) {
        const QDir dir(d + QStringLiteral("/applications"));
        for (const QString &f : dir.entryList({QStringLiteral("*.desktop")}, QDir::Files)) {
            if (seen.contains(f))
                continue;
            seen << f;
            QFile file(dir.filePath(f));
            if (!file.open(QIODevice::ReadOnly))
                continue;
            const DesktopEntry e = parseDesktopEntry(file.readAll());
            if (e.valid && !e.deleted && !e.exec.isEmpty())
                out.append({f, e});
        }
    }
    return out;
}

QVariantMap describe(const App &a)
{
    return {{QStringLiteral("id"), a.id}, {QStringLiteral("name"), a.e.name}, {QStringLiteral("icon"), a.e.icon}};
}

// mimeapps.list dans l'ordre de priorité de la norme (variante « kde- » d'abord, la session étant KDE).
QStringList mimeappsFiles()
{
    QStringList files;
    const QStringList prefixes{QStringLiteral("kde-"), QString()};
    QStringList configDirs{QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)};
    configDirs += qEnvironmentVariable("XDG_CONFIG_DIRS", QStringLiteral("/etc/xdg")).split(QLatin1Char(':'), Qt::SkipEmptyParts);
    for (const QString &d : configDirs)
        for (const QString &p : prefixes)
            files << d + QLatin1Char('/') + p + QStringLiteral("mimeapps.list");
    for (const QString &d : dataDirs())
        for (const QString &p : prefixes)
            files << d + QStringLiteral("/applications/") + p + QStringLiteral("mimeapps.list");
    return files;
}

QString readFile(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

} // namespace

DefaultApps::DefaultApps(QObject *parent) : QObject(parent) {}

QVariantMap DefaultApps::defaultFor(const QString &mime) const
{
    const QList<App> apps = installed();
    auto find = [&apps](const QString &id) -> const App * {
        for (const App &a : apps)
            if (a.id == id)
                return &a;
        return nullptr;
    };
    for (const QString &file : mimeappsFiles()) {
        const QString text = readFile(file);
        if (text.isEmpty())
            continue;
        for (const QString &id : mimeapps::readDefaults(text).value(mime))
            if (const App *a = find(id))
                return describe(*a);
    }
    // Aucun choix enregistré : une application VinX qui annonce ce type, sinon la première.
    const App *any = nullptr;
    for (const App &a : apps)
        if (a.e.mimeTypes.contains(mime)) {
            if (a.id.startsWith(QLatin1String("org.vinx.")))
                return describe(a);
            if (!any)
                any = &a;
        }
    if (any)
        return describe(*any);
    return {};
}

QVariantList DefaultApps::appsFor(const QString &mime) const
{
    const QString def = defaultFor(mime).value(QStringLiteral("id")).toString();
    QVariantList first, rest;
    for (const App &a : installed()) {
        if (!a.e.mimeTypes.contains(mime))
            continue;
        QVariantMap m = describe(a);
        m.insert(QStringLiteral("isDefault"), a.id == def);
        (a.id == def ? first : rest).append(m);
    }
    std::sort(rest.begin(), rest.end(), [](const QVariant &x, const QVariant &y) {
        return x.toMap().value(QStringLiteral("name")).toString().localeAwareCompare(y.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
    return first + rest;
}

QVariantList DefaultApps::categories() const
{
    QVariantList out;
    for (const mimeapps::Category &c : mimeapps::categories()) {
        const QString key = c.mimes.first();
        out.append(QVariantMap{{QStringLiteral("id"), QString::fromLatin1(c.id)}, {QStringLiteral("label"), tr(c.label)},
                               {QStringLiteral("current"), defaultFor(key)}, {QStringLiteral("apps"), appsFor(key)}});
    }
    return out;
}

void DefaultApps::writeDefaults(const QStringList &mimes, const QString &desktopId)
{
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    QDir().mkpath(config);
    // mimeapps.list, et kde-mimeapps.list s'il existe (il passe avant dans la session KDE).
    for (const QString &name : {QStringLiteral("mimeapps.list"), QStringLiteral("kde-mimeapps.list")}) {
        const QString path = config + QLatin1Char('/') + name;
        if (name.startsWith(QLatin1String("kde-")) && !QFile::exists(path))
            continue;
        QSaveFile f(path);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(mimeapps::setDefaults(readFile(path), mimes, desktopId).toUtf8());
            f.commit();
        }
    }
    ++m_revision;
    Q_EMIT changed();
}

void DefaultApps::setCategory(const QString &categoryId, const QString &desktopId)
{
    for (const mimeapps::Category &c : mimeapps::categories())
        if (QLatin1String(c.id) == categoryId) {
            // Seulement les types que l'application annonce (sauf le premier, toujours écrit).
            QStringList mimes{c.mimes.first()};
            for (const App &a : installed())
                if (a.id == desktopId)
                    for (const QString &m : c.mimes.mid(1))
                        if (a.e.mimeTypes.contains(m))
                            mimes << m;
            writeDefaults(mimes, desktopId);
        }
}

void DefaultApps::setDefault(const QString &mime, const QString &desktopId) { writeDefaults({mime}, desktopId); }

// Par l'extension d'abord (ce que l'utilisateur attend pour « Ouvrir avec »), sinon par le contenu.
QString DefaultApps::mimeOf(const QString &path) const
{
    const QMimeDatabase db;
    const QMimeType byName = db.mimeTypeForFile(path, QMimeDatabase::MatchExtension);
    if (byName.isValid() && !byName.isDefault())
        return byName.name();
    return db.mimeTypeForFile(path).name();
}

QString DefaultApps::mimeDescription(const QString &mime) const { return QMimeDatabase().mimeTypeForName(mime).comment(); }

bool DefaultApps::openWith(const QString &desktopId, const QString &path) const
{
    for (const App &a : installed())
        if (a.id == desktopId) {
            QStringList args = mimeapps::execWithFile(QProcess::splitCommand(a.e.exec), path);
            if (args.isEmpty())
                return false;
            const QString program = args.takeFirst();
            return vinxStartDetached(program, args);
        }
    return false;
}
