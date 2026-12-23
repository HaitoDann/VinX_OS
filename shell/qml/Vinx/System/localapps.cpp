#include "localapps.h"
#include "pkgfile.h"
#include "syscmd.h"
#include "sysparse.h"

#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>

namespace {

// Comme runCommand, mais sortie brute (icônes extraites des paquets).
void runBinary(QObject *ctx, const QString &program, const QStringList &args, std::function<void(bool, const QByteArray &)> done)
{
    auto *p = new QProcess(ctx);
    QObject::connect(p, &QProcess::finished, ctx, [p, done](int code, QProcess::ExitStatus st) {
        p->deleteLater();
        done(st == QProcess::NormalExit && code == 0, p->readAllStandardOutput());
    });
    QObject::connect(p, &QProcess::errorOccurred, ctx, [p, done](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart) { p->deleteLater(); done(false, {}); }
    });
    QTimer::singleShot(30000, p, [p] { if (p->state() != QProcess::NotRunning) p->kill(); });
    p->start(program, args);
}

QSettings &settings()
{
    static QSettings s(QSettings::IniFormat, QSettings::UserScope, QStringLiteral("vinx"), QStringLiteral("shell"));
    return s;
}

QString appsDesktopDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/applications");
}

// Chemin d'un fichier listé par unsquashfs (« squashfs-root/AppRun ») sans le dossier de tête.
QString stripRoot(QString p)
{
    if (p.startsWith(QLatin1String("squashfs-root/"))) p = p.mid(14);
    else if (p == QLatin1String("squashfs-root")) p.clear();
    return p;
}

// Valeur d'Exec= : chemin entre guillemets, caractères spéciaux échappés (spécification Desktop Entry).
QString execQuote(const QString &path)
{
    QString s = path;
    for (const char *c : {"\\", "\"", "`", "$"})
        s.replace(QString::fromLatin1(c), QStringLiteral("\\") + QString::fromLatin1(c));
    return QLatin1Char('"') + s + QLatin1Char('"');
}

} // namespace

LocalApps::LocalApps(QObject *parent)
    : QObject(parent)
{
    refreshInstalled();
}

QString LocalApps::cacheDir() const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/vinx/installer");
    QDir().mkpath(dir);
    return dir;
}

QString LocalApps::saveIcon(const QByteArray &data, const QString &ext)
{
    if (data.isEmpty())
        return {};
    const QString file = cacheDir() + QLatin1Char('/') + QString::fromLatin1(QCryptographicHash::hash(data, QCryptographicHash::Sha1).toHex().left(16))
        + QLatin1Char('.') + ext;
    QFile f(file);
    if (!f.exists() && f.open(QIODevice::WriteOnly))
        f.write(data);
    return QUrl::fromLocalFile(file).toString();
}

void LocalApps::setInfo(const QString &key, const QVariant &value)
{
    m_info.insert(key, value);
    Q_EMIT infoChanged();
}

void LocalApps::stepDone()
{
    if (m_pendingSteps > 0)
        --m_pendingSteps;
    Q_EMIT infoChanged();
}

void LocalApps::setState(const QString &state, const QString &message, int progress)
{
    m_state = state;
    m_message = message;
    m_progress = progress;
    Q_EMIT stateChanged();
}

void LocalApps::inspect(const QString &path)
{
    ++m_serial;
    m_pendingSteps = 0;
    m_desktopId.clear();
    setState(QString());
    const QFileInfo fi(path);
    const QString kind = pkgfile::kindOf(path);
    m_info = {{QStringLiteral("kind"), kind}, {QStringLiteral("path"), fi.absoluteFilePath()}, {QStringLiteral("fileName"), fi.fileName()},
              {QStringLiteral("size"), pkgfile::humanSize(fi.size())}, {QStringLiteral("compatible"), true},
              {QStringLiteral("action"), QStringLiteral("install")}, {QStringLiteral("exists"), fi.isFile()}};
    if (!fi.isFile() || kind.isEmpty()) {
        Q_EMIT infoChanged();
        return;
    }
    // Hors du dossier personnel (clé USB, /tmp…) : la provenance n'est pas connue.
    m_info.insert(QStringLiteral("fromDownloads"),
                  fi.absoluteFilePath().startsWith(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) + QLatin1Char('/')));
    if (kind == QLatin1String("deb"))
        inspectDeb(fi.absoluteFilePath());
    else if (kind == QLatin1String("appimage"))
        inspectAppImage(fi.absoluteFilePath());
    else
        inspectFlatpakRef(fi.absoluteFilePath());
    Q_EMIT infoChanged();
}

// ---------- Paquet Debian ----------

void LocalApps::inspectDeb(const QString &path)
{
    const int serial = m_serial;
    m_pendingSteps = 2;
    runCommand(this, QStringLiteral("dpkg-deb"), {QStringLiteral("-f"), path}, [=](bool ok, const QString &out, const QString &) {
        if (serial != m_serial) return;
        if (!ok) {
            m_info.insert(QStringLiteral("broken"), true);
            m_pendingSteps = 0;
            Q_EMIT infoChanged();
            return;
        }
        const QVariantMap c = pkgfile::parseDebControl(out);
        const QString pkg = c.value(QStringLiteral("Package")).toString();
        m_info.insert(QStringLiteral("package"), pkg);
        // Le lanceur, lu en parallèle, peut avoir déjà donné le vrai nom et une meilleure description.
        const auto orKeep = [this](const QString &key, const QString &value) { if (m_info.value(key).toString().isEmpty()) m_info.insert(key, value); };
        orKeep(QStringLiteral("name"), pkg);
        orKeep(QStringLiteral("summary"), c.value(QStringLiteral("summary")).toString());
        m_info.insert(QStringLiteral("version"), c.value(QStringLiteral("Version")));
        m_info.insert(QStringLiteral("description"), c.value(QStringLiteral("description")));
        m_info.insert(QStringLiteral("publisher"), c.value(QStringLiteral("publisher")));
        m_info.insert(QStringLiteral("homepage"), c.value(QStringLiteral("Homepage")));
        m_info.insert(QStringLiteral("arch"), c.value(QStringLiteral("Architecture")));
        Q_EMIT infoChanged();

        // Architecture du système (amd64…).
        ++m_pendingSteps;
        runCommand(this, QStringLiteral("dpkg"), {QStringLiteral("--print-architecture")}, [=](bool, const QString &arch, const QString &) {
            if (serial != m_serial) return;
            m_info.insert(QStringLiteral("compatible"), pkgfile::archCompatible(m_info.value(QStringLiteral("arch")).toString(), arch.trimmed()));
            stepDone();
        });
        // Version déjà installée.
        ++m_pendingSteps;
        runCommand(this, QStringLiteral("dpkg-query"), {QStringLiteral("-W"), QStringLiteral("-f=${db:Status-Abbrev} ${Version}"), pkg},
                   [=](bool, const QString &q, const QString &) {
                       if (serial != m_serial) return;
                       const QString installed = q.startsWith(QLatin1String("ii")) ? q.section(QLatin1Char(' '), 1).trimmed() : QString();
                       m_info.insert(QStringLiteral("installedVersion"), installed);
                       m_info.insert(QStringLiteral("action"), pkgfile::debAction(installed, m_info.value(QStringLiteral("version")).toString()));
                       stepDone();
                   });
        // Composants à ajouter (simulation, sans droits).
        ++m_pendingSteps;
        runCommand(this, QStringLiteral("apt-get"), {QStringLiteral("-s"), QStringLiteral("-q"), QStringLiteral("install"), path},
                   [=](bool ok, const QString &sim, const QString &) {
                       if (serial != m_serial) return;
                       m_info.insert(QStringLiteral("extras"), pkgfile::simulatedExtras(sim, pkg));
                       m_info.insert(QStringLiteral("depsProblem"), !ok);
                       stepDone();
                   }, 60000);
        stepDone();
    });
    // Contenu du paquet : lanceur (.desktop) pour le vrai nom, et icône.
    runCommand(this, QStringLiteral("dpkg-deb"), {QStringLiteral("-c"), path}, [=](bool ok, const QString &out, const QString &) {
        if (serial != m_serial) return;
        QStringList files;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            // « -rw-r--r-- root/root 1234 2024-01-01 00:00 ./usr/share/… [-> cible] »
            QString p = line.section(QLatin1Char(' '), 5, -1, QString::SectionSkipEmpty);
            p = p.section(QStringLiteral(" -> "), 0, 0);
            if (!p.isEmpty()) files << p;
        }
        QString desktop;
        for (const QString &f : std::as_const(files))
            if (f.contains(QLatin1String("usr/share/applications/")) && f.endsWith(QLatin1String(".desktop"))) { desktop = f; break; }
        auto extract = [=](const QString &member, std::function<void(bool, const QByteArray &)> done) {
            runBinary(this, QStringLiteral("sh"), {QStringLiteral("-c"), QStringLiteral("dpkg-deb --fsys-tarfile \"$1\" | tar -xOf - \"$2\""),
                                                   QStringLiteral("sh"), path, member}, done);
        };
        auto pickIcon = [=](const QString &hint) {
            const QString icon = pkgfile::bestIcon(files, hint.isEmpty() ? m_info.value(QStringLiteral("package")).toString() : hint);
            if (icon.isEmpty()) { stepDone(); return; }
            const QString member = files.contains(QStringLiteral("./") + icon) ? QStringLiteral("./") + icon : icon;
            extract(member, [=](bool ok, const QByteArray &data) {
                if (serial != m_serial) return;
                if (ok) m_info.insert(QStringLiteral("iconUrl"), saveIcon(data, QFileInfo(icon).suffix()));
                stepDone();
            });
        };
        if (!ok || desktop.isEmpty()) {
            findAlternative(m_info.value(QStringLiteral("package")).toString());
            pickIcon(QString());
            return;
        }
        extract(desktop, [=](bool ok, const QByteArray &data) {
            if (serial != m_serial) return;
            const QVariantMap d = ok ? pkgfile::parseDesktopEntry(QString::fromUtf8(data)) : QVariantMap();
            const QString name = d.value(QStringLiteral("Name")).toString();
            if (!name.isEmpty()) {
                m_info.insert(QStringLiteral("name"), name);
                findAlternative(name);
            }
            if (!d.value(QStringLiteral("Comment")).toString().isEmpty())
                m_info.insert(QStringLiteral("summary"), d.value(QStringLiteral("Comment")));
            m_info.insert(QStringLiteral("desktopId"), QFileInfo(desktop).completeBaseName());
            const QString iconName = QFileInfo(d.value(QStringLiteral("Icon")).toString()).completeBaseName();
            pickIcon(iconName);
        });
    });
}

// ---------- AppImage ----------

void LocalApps::inspectAppImage(const QString &path)
{
    const int serial = m_serial;
    const QVariantMap guess = pkgfile::appImageNameFromFile(path);
    m_info.insert(QStringLiteral("name"), guess.value(QStringLiteral("name")));
    m_info.insert(QStringLiteral("version"), guess.value(QStringLiteral("version")));
    // Déjà ajoutée (même fichier dans ~/Applications) ?
    const QString target = QDir::homePath() + QStringLiteral("/Applications/") + QFileInfo(path).fileName();
    if (QFileInfo(path).absoluteFilePath() == target || QFileInfo::exists(target))
        m_info.insert(QStringLiteral("action"), QStringLiteral("added"));
    QFile f(path);
    qint64 offset = 0;
    if (f.open(QIODevice::ReadOnly))
        offset = pkgfile::elfEnd(f.read(64));
    if (offset <= 0 || !hasCommand(QStringLiteral("unsquashfs"))) {
        findAlternative(guess.value(QStringLiteral("name")).toString());
        return;
    }
    // Lecture de l'image squashfs intégrée, sans exécuter l'AppImage.
    const QString off = QString::number(offset);
    m_pendingSteps = 1;
    runCommand(this, QStringLiteral("unsquashfs"), {QStringLiteral("-o"), off, QStringLiteral("-lls"), path}, [=](bool ok, const QString &out, const QString &) {
        if (serial != m_serial) return;
        // Racine de l'image : fichier .desktop et icônes, liens symboliques résolus (.DirIcon → icône).
        QStringList files;
        QHash<QString, QString> links;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            QString p = line.section(QLatin1Char(' '), 5, -1, QString::SectionSkipEmpty);
            const QString target = p.section(QStringLiteral(" -> "), 1);
            p = stripRoot(p.section(QStringLiteral(" -> "), 0, 0));
            if (p.isEmpty()) continue;
            files << p;
            if (!target.isEmpty()) links.insert(p, target);
        }
        auto resolve = [links](QString p) {
            for (int i = 0; i < 4 && links.contains(p); ++i) {
                const QString t = links.value(p);
                p = t.startsWith(QLatin1Char('/')) ? t.mid(1) : QDir::cleanPath(QFileInfo(p).path() + QLatin1Char('/') + t);
                if (p.startsWith(QLatin1String("./"))) p = p.mid(2);
            }
            return p;
        };
        auto cat = [=](const QString &member, std::function<void(bool, const QByteArray &)> done) {
            runBinary(this, QStringLiteral("unsquashfs"), {QStringLiteral("-o"), off, QStringLiteral("-cat"), path, member}, done);
        };
        QString desktop;
        for (const QString &p : std::as_const(files))
            if (!p.contains(QLatin1Char('/')) && p.endsWith(QLatin1String(".desktop"))) { desktop = p; break; }
        auto pickIcon = [=](const QString &hint) {
            QStringList rootFiles;
            for (const QString &p : files) if (!p.contains(QLatin1Char('/'))) rootFiles << p;
            QString icon = pkgfile::bestIcon(rootFiles, hint);
            if (icon.isEmpty()) icon = pkgfile::bestIcon(files, hint);
            if (icon.isEmpty() && files.contains(QStringLiteral(".DirIcon"))) icon = QStringLiteral(".DirIcon");
            if (icon.isEmpty()) { stepDone(); return; }
            const QString real = resolve(icon);
            cat(real, [=](bool ok, const QByteArray &data) {
                if (serial != m_serial) return;
                const bool svg = data.trimmed().startsWith("<") || real.endsWith(QLatin1String(".svg"));
                if (ok) m_info.insert(QStringLiteral("iconUrl"), saveIcon(data, svg ? QStringLiteral("svg") : QStringLiteral("png")));
                stepDone();
            });
        };
        if (!ok || desktop.isEmpty()) {
            findAlternative(m_info.value(QStringLiteral("name")).toString());
            pickIcon(QString());
            return;
        }
        cat(resolve(desktop), [=](bool ok, const QByteArray &data) {
            if (serial != m_serial) return;
            const QVariantMap d = ok ? pkgfile::parseDesktopEntry(QString::fromUtf8(data)) : QVariantMap();
            if (!d.value(QStringLiteral("Name")).toString().isEmpty()) m_info.insert(QStringLiteral("name"), d.value(QStringLiteral("Name")));
            if (!d.value(QStringLiteral("Comment")).toString().isEmpty()) m_info.insert(QStringLiteral("summary"), d.value(QStringLiteral("Comment")));
            if (!d.value(QStringLiteral("X-AppImage-Version")).toString().isEmpty())
                m_info.insert(QStringLiteral("version"), d.value(QStringLiteral("X-AppImage-Version")));
            m_info.insert(QStringLiteral("categories"), d.value(QStringLiteral("Categories")));
            findAlternative(m_info.value(QStringLiteral("name")).toString());
            pickIcon(d.value(QStringLiteral("Icon")).toString());
        });
    });
}

// ---------- Référence Flatpak ----------

void LocalApps::inspectFlatpakRef(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return;
    const QVariantMap r = pkgfile::parseFlatpakRef(QString::fromUtf8(f.read(1 << 20)));
    const QString id = r.value(QStringLiteral("Name")).toString();
    m_info.insert(QStringLiteral("appId"), id);
    m_info.insert(QStringLiteral("name"), r.value(QStringLiteral("Title")).toString().isEmpty() ? id : r.value(QStringLiteral("Title")));
    m_info.insert(QStringLiteral("summary"), r.value(QStringLiteral("Comment")));
    m_info.insert(QStringLiteral("homepage"), r.value(QStringLiteral("Homepage")));
    m_info.insert(QStringLiteral("publisher"), QUrl(r.value(QStringLiteral("Url")).toString()).host());
    m_info.insert(QStringLiteral("size"), QString());   // inconnue avant le téléchargement
    m_info.insert(QStringLiteral("broken"), id.isEmpty());
    if (id.isEmpty()) return;
    const int serial = m_serial;
    m_pendingSteps = 1;
    runCommand(this, QStringLiteral("flatpak"), {QStringLiteral("info"), QStringLiteral("--user"), id}, [=](bool ok, const QString &, const QString &) {
        if (serial != m_serial) return;
        if (ok) m_info.insert(QStringLiteral("action"), QStringLiteral("reinstall"));
        stepDone();
    });
}

// Même application dans le Store (Flathub) : proposée en premier (isolée, mise à jour toute seule).
void LocalApps::findAlternative(const QString &name)
{
    if (name.isEmpty() || !hasCommand(QStringLiteral("flatpak")) || m_info.value(QStringLiteral("kind")) == QLatin1String("flatpakref"))
        return;
    const int serial = m_serial;
    ++m_pendingSteps;
    runCommand(this, QStringLiteral("flatpak"), {QStringLiteral("search"), QStringLiteral("--columns=application,name,remotes"), name},
               [=](bool ok, const QString &out, const QString &) {
                   if (serial != m_serial) return;
                   if (ok) {
                       for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                           const QStringList cols = line.split(QLatin1Char('\t'));
                           if (cols.size() >= 2 && cols.at(1).trimmed().compare(name, Qt::CaseInsensitive) == 0) {
                               m_info.insert(QStringLiteral("alternative"), QVariantMap{{QStringLiteral("source"), QStringLiteral("flathub")},
                                                                                        {QStringLiteral("id"), cols.at(0).trimmed()},
                                                                                        {QStringLiteral("name"), cols.at(1).trimmed()}});
                               break;
                           }
                       }
                   }
                   stepDone();
               }, 20000);
}

// ---------- Installation ----------

void LocalApps::runTracked(const QString &program, const QStringList &args, const QString &okMessage, const QString &failMessage,
                           const std::function<void(bool)> &after)
{
    if (m_proc)
        return;
    setState(QStringLiteral("working"), QString(), 0);
    m_proc = new QProcess(this);
    m_proc->setProcessChannelMode(QProcess::MergedChannels);
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("LANG"), QStringLiteral("C.UTF-8"));
    env.insert(QStringLiteral("LC_ALL"), QStringLiteral("C.UTF-8"));
    m_proc->setProcessEnvironment(env);
    connect(m_proc, &QProcess::readyRead, this, [this] {
        while (m_proc->canReadLine()) {
            const int p = parseProgressLine(QString::fromUtf8(m_proc->readLine()));
            if (p >= 0 && p != m_progress) { m_progress = p; Q_EMIT stateChanged(); }
        }
    });
    connect(m_proc, &QProcess::finished, this, [=](int code, QProcess::ExitStatus st) {
        const bool ok = st == QProcess::NormalExit && code == 0;
        const QString log = QString::fromUtf8(m_proc->readAll());
        m_proc->deleteLater();
        m_proc = nullptr;
        if (after) after(ok);
        // Mot de passe refusé ou fenêtre fermée : pas une panne.
        const bool denied = log.contains(QLatin1String("Not authorized")) || log.contains(QLatin1String("not-authorized"));
        setState(ok ? QStringLiteral("done") : QStringLiteral("failed"),
                 ok ? okMessage : denied ? tr("Installation annulée : mot de passe administrateur non fourni.") : failMessage);
        refreshInstalled();
    });
    connect(m_proc, &QProcess::errorOccurred, this, [this, failMessage](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart) return;
        m_proc->deleteLater();
        m_proc = nullptr;
        setState(QStringLiteral("failed"), failMessage);
    });
    m_proc->start(program, args);
}

void LocalApps::install()
{
    const QString kind = m_info.value(QStringLiteral("kind")).toString();
    const QString path = m_info.value(QStringLiteral("path")).toString();
    const QString name = m_info.value(QStringLiteral("name")).toString();
    if (m_proc || path.isEmpty())
        return;
    if (kind == QLatin1String("deb")) {
        const QString pkg = m_info.value(QStringLiteral("package")).toString();
        runTracked(QStringLiteral("pkcon"), {QStringLiteral("--plain"), QStringLiteral("-y"), QStringLiteral("install-local"), path},
                   tr("%1 est installé.").arg(name), tr("L'installation de %1 a échoué.").arg(name), [=](bool ok) {
                       if (!ok) return;
                       // Retenu pour Store → Installées → « Depuis un fichier ».
                       QStringList debs = settings().value(QStringLiteral("localapps/debs")).toStringList();
                       if (!debs.contains(pkg)) debs << pkg;
                       settings().setValue(QStringLiteral("localapps/debs"), debs);
                       const QString icon = m_info.value(QStringLiteral("iconUrl")).toString();
                       if (!icon.isEmpty()) settings().setValue(QStringLiteral("localapps/icon-") + pkg, icon);
                       settings().sync();
                       m_desktopId = debDesktopId(pkg);
                   });
    } else if (kind == QLatin1String("flatpakref")) {
        const QString id = m_info.value(QStringLiteral("appId")).toString();
        runTracked(QStringLiteral("flatpak"), {QStringLiteral("install"), QStringLiteral("--user"), QStringLiteral("--noninteractive"),
                                               QStringLiteral("-y"), QStringLiteral("--from"), path},
                   tr("%1 est installé.").arg(name), tr("L'installation de %1 a échoué. Vérifiez la connexion à Internet.").arg(name),
                   [=](bool ok) { if (ok) m_desktopId = id; });
    } else if (kind == QLatin1String("appimage")) {
        setState(QStringLiteral("working"), QString(), -1);
        const bool ok = integrateAppImage();
        setState(ok ? QStringLiteral("done") : QStringLiteral("failed"),
                 ok ? tr("%1 est ajouté à vos applications.").arg(name) : tr("Impossible d'ajouter %1 (dossier Applications inaccessible ?).").arg(name));
        refreshInstalled();
    }
}

bool LocalApps::integrateAppImage()
{
    const QString src = m_info.value(QStringLiteral("path")).toString();
    const QString name = m_info.value(QStringLiteral("name")).toString();
    const QString slug = pkgfile::slug(name);
    const QString dir = QDir::homePath() + QStringLiteral("/Applications");
    if (!QDir().mkpath(dir))
        return false;
    QString dest = dir + QLatin1Char('/') + QFileInfo(src).fileName();
    if (QFileInfo(src).absoluteFilePath() != dest) {
        if (QFileInfo::exists(dest))
            QFile::remove(dest);   // même fichier ajouté à nouveau : la nouvelle copie remplace l'ancienne
        // Dans le dossier personnel (Téléchargements) : déplacée ; ailleurs (clé USB) : copiée.
        const bool inHome = src.startsWith(QDir::homePath() + QLatin1Char('/'));
        if (!(inHome ? QFile::rename(src, dest) : false) && !QFile::copy(src, dest))
            return false;
        if (inHome && QFileInfo::exists(src))
            QFile::remove(src);
    }
    QFile::setPermissions(dest, QFile::permissions(dest) | QFile::ExeOwner | QFile::ExeGroup | QFile::ExeOther);
    m_info.insert(QStringLiteral("path"), dest);

    // Icône copiée à côté des lanceurs (le cache peut être vidé).
    QString iconPath;
    const QString cached = QUrl(m_info.value(QStringLiteral("iconUrl")).toString()).toLocalFile();
    if (!cached.isEmpty() && QFileInfo::exists(cached)) {
        const QString iconDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/vinx/appimages");
        QDir().mkpath(iconDir);
        iconPath = iconDir + QLatin1Char('/') + slug + QLatin1Char('.') + QFileInfo(cached).suffix();
        QFile::remove(iconPath);
        QFile::copy(cached, iconPath);
    }
    QDir().mkpath(appsDesktopDir());
    const QString id = QStringLiteral("vinx-appimage-") + slug;
    QFile desk(appsDesktopDir() + QLatin1Char('/') + id + QStringLiteral(".desktop"));
    if (!desk.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text))
        return false;
    QString text = QStringLiteral("[Desktop Entry]\nType=Application\nName=%1\n").arg(name);
    if (!m_info.value(QStringLiteral("summary")).toString().isEmpty())
        text += QStringLiteral("Comment=%1\n").arg(m_info.value(QStringLiteral("summary")).toString());
    text += QStringLiteral("Exec=%1 %U\nTryExec=%2\n").arg(execQuote(dest), dest);
    text += QStringLiteral("Icon=%1\n").arg(iconPath.isEmpty() ? QStringLiteral("application-x-executable") : iconPath);
    if (!m_info.value(QStringLiteral("categories")).toString().isEmpty())
        text += QStringLiteral("Categories=%1\n").arg(m_info.value(QStringLiteral("categories")).toString());
    text += QStringLiteral("Terminal=false\nX-VinX-AppImage=%1\nX-VinX-Version=%2\n").arg(dest, m_info.value(QStringLiteral("version")).toString());
    desk.write(text.toUtf8());
    m_desktopId = id;
    return true;
}

bool LocalApps::openOnce()
{
    const QString path = m_info.value(QStringLiteral("path")).toString();
    if (m_info.value(QStringLiteral("kind")) != QLatin1String("appimage") || path.isEmpty())
        return false;
    QFile::setPermissions(path, QFile::permissions(path) | QFile::ExeOwner);
    return QProcess::startDetached(path, {});
}

QString LocalApps::debDesktopId(const QString &package) const
{
    QProcess p;
    p.start(QStringLiteral("dpkg-query"), {QStringLiteral("-L"), package});
    if (!p.waitForFinished(5000))
        return m_info.value(QStringLiteral("desktopId")).toString();
    for (const QString &f : QString::fromUtf8(p.readAllStandardOutput()).split(QLatin1Char('\n')))
        if (f.startsWith(QLatin1String("/usr/share/applications/")) && f.endsWith(QLatin1String(".desktop")))
            return QFileInfo(f).completeBaseName();
    return m_info.value(QStringLiteral("desktopId")).toString();
}

bool LocalApps::launchInstalled()
{
    if (m_info.value(QStringLiteral("kind")) == QLatin1String("flatpakref"))
        return QProcess::startDetached(QStringLiteral("flatpak"), {QStringLiteral("run"), m_info.value(QStringLiteral("appId")).toString()});
    if (m_desktopId.isEmpty())
        return false;
    return QProcess::startDetached(QStringLiteral("gtk-launch"), {m_desktopId});
}

bool LocalApps::pinInstalled()
{
    if (m_desktopId.isEmpty())
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.vinx.Shell"), QStringLiteral("/Shell"), QStringLiteral("org.vinx.Shell"),
                                                      QStringLiteral("pinApp"));
    msg.setArguments({m_desktopId});
    return QDBusConnection::sessionBus().send(msg);
}

// ---------- Installées depuis un fichier ----------

void LocalApps::refreshInstalled()
{
    QVariantList list;
    // AppImage ajoutées par VinX.
    const QDir dir(appsDesktopDir());
    for (const QFileInfo &fi : dir.entryInfoList({QStringLiteral("vinx-appimage-*.desktop")}, QDir::Files, QDir::Name)) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) continue;
        const QString text = QString::fromUtf8(f.readAll());
        const QVariantMap d = pkgfile::parseDesktopEntry(text);
        QString path, version;
        for (const QString &line : text.split(QLatin1Char('\n'))) {
            if (line.startsWith(QLatin1String("X-VinX-AppImage="))) path = line.mid(16);
            if (line.startsWith(QLatin1String("X-VinX-Version="))) version = line.mid(15);
        }
        const QString icon = d.value(QStringLiteral("Icon")).toString();
        list << QVariantMap{{QStringLiteral("kind"), QStringLiteral("appimage")}, {QStringLiteral("id"), path},
                            {QStringLiteral("desktopId"), fi.completeBaseName()},
                            {QStringLiteral("name"), d.value(QStringLiteral("Name"))}, {QStringLiteral("version"), version},
                            {QStringLiteral("iconUrl"), icon.startsWith(QLatin1Char('/')) ? QUrl::fromLocalFile(icon).toString() : QString()}};
    }
    // Paquets installés depuis un fichier, encore présents.
    settings().sync();
    const QStringList debs = settings().value(QStringLiteral("localapps/debs")).toStringList();
    if (!debs.isEmpty() && hasCommand(QStringLiteral("dpkg-query"))) {
        QProcess p;
        p.start(QStringLiteral("dpkg-query"), QStringList{QStringLiteral("-W"), QStringLiteral("-f=${Package}\\t${db:Status-Abbrev}\\t${Version}\\n")} + debs);
        p.waitForFinished(5000);
        for (const QString &line : QString::fromUtf8(p.readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList c = line.split(QLatin1Char('\t'));
            if (c.size() < 3 || !c.at(1).startsWith(QLatin1String("ii"))) continue;
            list << QVariantMap{{QStringLiteral("kind"), QStringLiteral("deb")}, {QStringLiteral("id"), c.at(0)}, {QStringLiteral("name"), c.at(0)},
                                {QStringLiteral("version"), c.at(2)},
                                {QStringLiteral("iconUrl"), settings().value(QStringLiteral("localapps/icon-") + c.at(0)).toString()}};
        }
    }
    if (list != m_installed) {
        m_installed = list;
        Q_EMIT installedChanged();
    }
}

void LocalApps::remove(const QString &kind, const QString &id, const QString &label)
{
    if (kind == QLatin1String("appimage")) {
        for (const QVariant &v : std::as_const(m_installed)) {
            const QVariantMap m = v.toMap();
            if (m.value(QStringLiteral("kind")) != QLatin1String("appimage") || m.value(QStringLiteral("id")) != id) continue;
            QFile::remove(appsDesktopDir() + QLatin1Char('/') + m.value(QStringLiteral("desktopId")).toString() + QStringLiteral(".desktop"));
            const QString icon = QUrl(m.value(QStringLiteral("iconUrl")).toString()).toLocalFile();
            if (!icon.isEmpty()) QFile::remove(icon);
            // Seulement un fichier rangé par VinX dans ~/Applications.
            if (id.startsWith(QDir::homePath() + QStringLiteral("/Applications/"))) QFile::remove(id);
        }
        setState(QStringLiteral("done"), tr("%1 a été supprimé.").arg(label));
        refreshInstalled();
    } else if (kind == QLatin1String("deb")) {
        runTracked(QStringLiteral("pkcon"), {QStringLiteral("--plain"), QStringLiteral("-y"), QStringLiteral("remove"), id},
                   tr("%1 a été supprimé.").arg(label), tr("La suppression de %1 a échoué.").arg(label), [=](bool ok) {
                       if (!ok) return;
                       QStringList debs = settings().value(QStringLiteral("localapps/debs")).toStringList();
                       debs.removeAll(id);
                       settings().setValue(QStringLiteral("localapps/debs"), debs);
                       settings().remove(QStringLiteral("localapps/icon-") + id);
                       settings().sync();
                   });
    }
}
