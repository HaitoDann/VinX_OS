#include "fileops.h"
#include "folderentry.h"
#include "trashspec.h"
#include "devices.h"
#include "gvfs.h"
#include "quicklook.h"

#include <QClipboard>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QMimeDatabase>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QProcess>
#include <QThread>
#include <QTimer>

#ifdef VINX_HAVE_KIO
#include <KIO/CopyJob>
#include <KIO/Job>
#include <KIO/DeleteJob>
#include <KIO/RestoreJob>
#include <KIO/EmptyTrashJob>
#include <KIO/JobUiDelegateFactory>
#include <KIO/MkdirJob>
#include <KIO/OpenUrlJob>
#endif

namespace {
const QString kCutMime = QStringLiteral("application/x-kde-cutselection");

#ifndef VINX_HAVE_KIO
// Copie récursive locale ; le nom de destination est rendu unique en cas de conflit.
bool copyRecursive(const QString &src, const QString &destDir, QString *error, bool replace = false)
{
    const QFileInfo fi(src);
    const QDir dest(destDir);
    if (replace && dest.exists(fi.fileName()) && QFileInfo(dest.filePath(fi.fileName())).absoluteFilePath() != fi.absoluteFilePath()) {
        const QFileInfo old(dest.filePath(fi.fileName()));
        if (!(old.isDir() && !old.isSymLink() ? QDir(old.absoluteFilePath()).removeRecursively() : QFile::remove(old.absoluteFilePath()))) {
            *error = QObject::tr("Impossible de remplacer « %1 ».").arg(fi.fileName());
            return false;
        }
    }
    const QString name = uniqueName(fi.fileName(), [&dest](const QString &n) { return dest.exists(n); });
    const QString target = dest.filePath(name);
    if (fi.isDir() && !fi.isSymLink()) {
        if (QDir(destDir + QLatin1Char('/')).absolutePath().startsWith(fi.absoluteFilePath() + QLatin1Char('/'))
            || QDir(destDir).absolutePath() == fi.absoluteFilePath()) {
            *error = QObject::tr("Impossible de copier un dossier dans lui-même.");
            return false;
        }
        if (!dest.mkdir(name)) {
            *error = QObject::tr("Impossible de créer « %1 ».").arg(name);
            return false;
        }
        const QFileInfoList children = QDir(src).entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
        for (const QFileInfo &c : children)
            if (!copyRecursive(c.absoluteFilePath(), target, error, false))
                return false;
        return true;
    }
    if (!QFile::copy(src, target)) {
        *error = QObject::tr("Impossible de copier « %1 ».").arg(fi.fileName());
        return false;
    }
    return true;
}
#endif
}

QStringList FileOps::conflicts(const QList<QUrl> &urls, const QUrl &destDir) const
{
    QStringList out;
    if (!destDir.isLocalFile())
        return out;
    const QDir dest(destDir.toLocalFile());
    for (const QUrl &u : urls) {
        if (!u.isLocalFile())
            continue;
        const QFileInfo fi(u.toLocalFile());
        if (fi.absolutePath() == dest.absolutePath())
            continue;   // même dossier : copie = doublon « (2) », déplacement = rien
        if (dest.exists(fi.fileName()))
            out.append(fi.fileName());
    }
    return out;
}

static QList<QUrl> withoutConflicts(const QList<QUrl> &urls, const QStringList &names)
{
    QList<QUrl> out;
    for (const QUrl &u : urls)
        if (!names.contains(u.fileName()))
            out.append(u);
    return out;
}

FileOps::FileOps(QObject *parent)
    : QObject(parent)
{
    if (auto *cb = QGuiApplication::clipboard())
        connect(cb, &QClipboard::dataChanged, this, &FileOps::clipboardChanged);
}

bool FileOps::validName(const QString &name)
{
    const QString n = name.trimmed();
    return !n.isEmpty() && n != QLatin1String(".") && n != QLatin1String("..") && !n.contains(QLatin1Char('/'));
}

void FileOps::begin(const QString &task)
{
    ++m_jobs;
    m_task = task;
    m_progress = -1;
    Q_EMIT busyChanged();
    Q_EMIT progressChanged();
}

void FileOps::finish(bool ok, const QString &error)
{
    m_jobs = qMax(0, m_jobs - 1);
    if (m_jobs == 0) {
        m_task.clear();
        m_progress = -1;
    }
    Q_EMIT busyChanged();
    Q_EMIT progressChanged();
    if (!ok && !error.isEmpty())
        Q_EMIT failed(error);
    Q_EMIT done();
}

#ifdef VINX_HAVE_KIO
static void track(FileOps *self, KJob *job, std::function<void(bool, const QString &)> finish, std::function<void(int)> progress)
{
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoWarningHandlingEnabled, nullptr));
    QObject::connect(job, &KJob::percentChanged, self, [progress](KJob *, unsigned long p) { progress(int(p)); });
    QObject::connect(job, &KJob::result, self, [finish](KJob *j) {
        // Annulation par l'utilisateur (dialogue de conflit) : pas un échec à signaler.
        const bool ok = j->error() == 0;
        finish(ok, ok || j->error() == KIO::ERR_USER_CANCELED ? QString() : j->errorString());
    });
    job->start();
}
#endif

void FileOps::runInThread(const std::function<QString(const std::function<void(int)> &)> &work)
{
    QThread *thread = QThread::create([this, work] {
        const QString error = work([this](int p) {
            QMetaObject::invokeMethod(this, [this, p] { m_progress = p; Q_EMIT progressChanged(); }, Qt::QueuedConnection);
        });
        QMetaObject::invokeMethod(this, [this, error] { finish(error.isEmpty(), error); }, Qt::QueuedConnection);
    });
    connect(thread, &QThread::finished, thread, &QObject::deleteLater);
    thread->start();
}

void FileOps::copy(const QList<QUrl> &input, const QUrl &destDir, int conflict)
{
    const QList<QUrl> urls = conflict == Skip ? withoutConflicts(input, conflicts(input, destDir)) : input;
    if (urls.isEmpty())
        return;
    begin(tr("Copie de %n élément(s)", "", int(urls.size())));
#ifdef VINX_HAVE_KIO
    auto *job = KIO::copy(urls, destDir, conflict == Replace ? KIO::Overwrite : KIO::DefaultFlags);
    job->setAutoRename(conflict == KeepBoth);
    track(this, job, [this](bool ok, const QString &e) { finish(ok, e); },
          [this](int p) { m_progress = p; Q_EMIT progressChanged(); });
#else
    // Fil séparé : la fenêtre reste utilisable pendant une longue copie (ADR 0054).
    runInThread([urls, destDir, conflict](const std::function<void(int)> &report) -> QString {
        QString error;
        int done = 0;
        for (const QUrl &u : urls) {
            if (!copyRecursive(u.toLocalFile(), destDir.toLocalFile(), &error, conflict == Replace))
                return error.isEmpty() ? tr("La copie a échoué.") : error;
            report(++done * 100 / int(urls.size()));
        }
        return {};
    });
#endif
}

void FileOps::move(const QList<QUrl> &input, const QUrl &destDir, int conflict)
{
    const QList<QUrl> urls = conflict == Skip ? withoutConflicts(input, conflicts(input, destDir)) : input;
    if (urls.isEmpty())
        return;
    begin(tr("Déplacement de %n élément(s)", "", int(urls.size())));
#ifdef VINX_HAVE_KIO
    auto *job = KIO::move(urls, destDir, conflict == Replace ? KIO::Overwrite : KIO::DefaultFlags);
    job->setAutoRename(conflict == KeepBoth);
    track(this, job, [this](bool ok, const QString &e) { finish(ok, e); },
          [this](int p) { m_progress = p; Q_EMIT progressChanged(); });
#else
    runInThread([urls, destDir, conflict](const std::function<void(int)> &report) -> QString {
        QString error;
        int done = 0;
        const QDir dest(destDir.toLocalFile());
        for (const QUrl &u : urls) {
            const QFileInfo fi(u.toLocalFile());
            if (fi.absolutePath() == dest.absolutePath())
                continue;   // déjà dans ce dossier
            if (dest.absolutePath().startsWith(fi.absoluteFilePath() + QLatin1Char('/')))
                return tr("Impossible de déplacer un dossier dans lui-même.");
            if (conflict == Replace && dest.exists(fi.fileName())) {
                const QFileInfo old(dest.filePath(fi.fileName()));
                if (!(old.isDir() ? QDir(old.absoluteFilePath()).removeRecursively() : QFile::remove(old.absoluteFilePath())))
                    return tr("Impossible de remplacer « %1 ».").arg(fi.fileName());
            }
            const QString name = uniqueName(fi.fileName(), [&dest](const QString &n) { return dest.exists(n); });
            if (QFile::rename(fi.absoluteFilePath(), dest.filePath(name))) {
                report(++done * 100 / int(urls.size()));
                continue;
            }
            // Autre disque : copie puis suppression.
            if (!copyRecursive(fi.absoluteFilePath(), dest.absolutePath(), &error))
                return error;
            const bool removed = fi.isDir() ? QDir(fi.absoluteFilePath()).removeRecursively() : QFile::remove(fi.absoluteFilePath());
            if (!removed)
                return tr("« %1 » a été copié mais pas supprimé de son emplacement d'origine.").arg(fi.fileName());
            report(++done * 100 / int(urls.size()));
        }
        return {};
    });
#endif
}

void FileOps::trash(const QList<QUrl> &urls)
{
    if (urls.isEmpty())
        return;
    begin(tr("Mise à la corbeille"));
#ifdef VINX_HAVE_KIO
    track(this, KIO::trash(urls), [this](bool ok, const QString &e) { finish(ok, e); },
          [this](int p) { m_progress = p; Q_EMIT progressChanged(); });
#else
    QTimer::singleShot(0, this, [this, urls] {
        for (const QUrl &u : urls)
            if (!QFile::moveToTrash(u.toLocalFile()))
                return finish(false, tr("Impossible de mettre « %1 » à la corbeille.").arg(u.fileName()));
        finish(true, {});
    });
#endif
}

void FileOps::emptyTrash()
{
    begin(tr("Vidage de la corbeille"));
#ifdef VINX_HAVE_KIO
    track(this, KIO::emptyTrash(), [this](bool ok, const QString &e) { finish(ok, e); }, [](int) {});
#else
    finish(trashspec::empty(), tr("Certains éléments de la corbeille n'ont pas pu être supprimés."));
#endif
}

void FileOps::restore(const QList<QUrl> &trashUrls)
{
#ifdef VINX_HAVE_KIO
    if (trashUrls.isEmpty())
        return;
    begin(tr("Restauration"));
    track(this, KIO::restoreFromTrash(trashUrls), [this](bool ok, const QString &e) { finish(ok, e); }, [](int) {});
#else
    if (trashUrls.isEmpty())
        return;
    begin(tr("Restauration"));
    for (const QUrl &u : trashUrls) {
        trashspec::Item it;
        const QString name = u.path().mid(1);
        if (!trashspec::find(name, &it) || trashspec::restore(it).isEmpty())
            return finish(false, tr("Impossible de restaurer « %1 ».").arg(name));
    }
    finish(true, {});
#endif
}

void FileOps::deletePermanently(const QList<QUrl> &urls)
{
    if (urls.isEmpty())
        return;
    begin(tr("Suppression"));
#ifdef VINX_HAVE_KIO
    track(this, KIO::del(urls), [this](bool ok, const QString &e) { finish(ok, e); },
          [this](int p) { m_progress = p; Q_EMIT progressChanged(); });
#else
    for (const QUrl &u : urls) {
        if (u.scheme() == QLatin1String("trash")) {
            trashspec::Item it;
            if (!trashspec::find(u.path().mid(1), &it) || !trashspec::erase(it))
                return finish(false, tr("Impossible de supprimer « %1 ».").arg(u.path().mid(1)));
            continue;
        }
        const QFileInfo fi(u.toLocalFile());
        if (!(fi.isDir() ? QDir(fi.absoluteFilePath()).removeRecursively() : QFile::remove(fi.absoluteFilePath())))
            return finish(false, tr("Impossible de supprimer « %1 ».").arg(fi.fileName()));
    }
    finish(true, {});
#endif
}

void FileOps::rename(const QUrl &url, const QString &newName)
{
    if (!validName(newName) || newName == url.fileName())
        return;
    const QUrl dest = url.adjusted(QUrl::RemoveFilename).resolved(QUrl(QUrl::toPercentEncoding(newName.trimmed())));
#ifdef VINX_HAVE_KIO
    begin(tr("Renommage"));
    track(this, KIO::moveAs(url, dest, KIO::HideProgressInfo), [this](bool ok, const QString &e) { finish(ok, e); }, [](int) {});
#else
    begin(tr("Renommage"));
    if (QFileInfo::exists(dest.toLocalFile()))
        return finish(false, tr("« %1 » existe déjà.").arg(newName));
    finish(QFile::rename(url.toLocalFile(), dest.toLocalFile()), tr("Impossible de renommer « %1 ».").arg(url.fileName()));
#endif
}

QString FileOps::createFolder(const QUrl &dir, const QString &baseName)
{
    // Le nom libre est déterminé localement (dossiers locaux) ; ailleurs, KIO signale le conflit.
    QString name = baseName;
    if (dir.isLocalFile()) {
        const QDir d(dir.toLocalFile());
        name = uniqueName(baseName, [&d](const QString &n) { return d.exists(n); });
    }
    const QUrl target = QUrl(dir.toString() + QLatin1Char('/')).resolved(QUrl(QUrl::toPercentEncoding(name)));
#ifdef VINX_HAVE_KIO
    begin(tr("Création d'un dossier"));
    track(this, KIO::mkdir(target), [this](bool ok, const QString &e) { finish(ok, e); }, [](int) {});
#else
    begin(tr("Création d'un dossier"));
    finish(QDir().mkdir(target.toLocalFile()), tr("Impossible de créer le dossier."));
#endif
    return name;
}

QString FileOps::createFile(const QUrl &dir, const QString &fileName)
{
    if (!dir.isLocalFile())
        return {};
    const QDir d(dir.toLocalFile());
    const QString name = uniqueName(fileName, [&d](const QString &n) { return d.exists(n); });
    QFile file(d.filePath(name));
    if (!file.open(QIODevice::WriteOnly | QIODevice::NewOnly)) {
        Q_EMIT failed(tr("Impossible de créer le fichier."));
        return {};
    }
    return name;
}

QString FileOps::extract(const QUrl &archive)
{
    if (!archive.isLocalFile())
        return {};
    const QFileInfo fi(archive.toLocalFile());
    QDir parent = fi.dir();
    const QString name = uniqueName(archiveStem(fi.fileName()), [&parent](const QString &n) { return parent.exists(n); });
    if (name.isEmpty() || !parent.mkdir(name)) {
        Q_EMIT failed(tr("Impossible de créer le dossier d'extraction."));
        return {};
    }
    const QString dest = parent.filePath(name);
    begin(tr("Extraction de « %1 »").arg(fi.fileName()));
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p, dest](int code, QProcess::ExitStatus st) {
        const bool ok = st == QProcess::NormalExit && code == 0;
        finish(ok, tr("L'archive n'a pas pu être extraite (format inconnu, abîmée ou protégée par un mot de passe)."));
        if (ok) {
            // Archive contenant un seul dossier : pas de « photos/photos », on remonte son contenu.
            QDir d(dest);
            const QFileInfoList top = d.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden);
            if (top.size() == 1 && top.first().isDir()) {
                QDir inner(top.first().absoluteFilePath());
                const QString innerName = top.first().fileName();
                bool moved = true;
                for (const QFileInfo &f : inner.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden))
                    if (f.fileName() == innerName || !QFile::rename(f.absoluteFilePath(), d.filePath(f.fileName())))
                        moved = false;
                if (moved)
                    d.rmdir(innerName);
            }
            Q_EMIT extracted(QUrl::fromLocalFile(dest));
        }
        else
            QDir(dest).removeRecursively();
        p->deleteLater();
    });
    p->start(QStringLiteral("bsdtar"), {QStringLiteral("-xf"), fi.absoluteFilePath(), QStringLiteral("-C"), dest});
    if (!p->waitForStarted(3000)) {
        finish(false, tr("L'outil d'archives (bsdtar) est absent : installez le paquet libarchive-tools."));
        QDir(dest).removeRecursively();
        p->deleteLater();
        return {};
    }
    return name;
}

QVariantMap FileOps::properties(const QUrl &url) const
{
    const QFileInfo fi(url.toLocalFile());
    static const QMimeDatabase db;
    const QMimeType mt = fi.isDir() ? db.mimeTypeForName(QStringLiteral("inode/directory")) : db.mimeTypeForFile(fi);
    return {{QStringLiteral("name"), fi.fileName().isEmpty() ? fi.absoluteFilePath() : fi.fileName()},
            {QStringLiteral("isDir"), fi.isDir()}, {QStringLiteral("size"), fi.isDir() ? qint64(-1) : fi.size()},
            {QStringLiteral("modified"), fi.lastModified()}, {QStringLiteral("created"), fi.birthTime()},
            {QStringLiteral("folder"), fi.absolutePath()}, {QStringLiteral("path"), fi.absoluteFilePath()},
            {QStringLiteral("mime"), mt.name()}, {QStringLiteral("mimeDescription"), mt.comment()},
            {QStringLiteral("readOnly"), fi.exists() && !fi.isWritable()}};
}

void FileOps::computeFolderSize(const QUrl &url)
{
    const QString root = url.toLocalFile();
    QThread *t = QThread::create([this, url, root] {
        qint64 bytes = 0;
        int items = 0;
        QDirIterator it(root, QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            const QFileInfo fi = it.fileInfo();
            ++items;
            if (!fi.isDir() && !fi.isSymLink())
                bytes += fi.size();
            if (items % 500 == 0)   // résultat partiel, pour les gros dossiers
                QMetaObject::invokeMethod(this, [this, url, bytes, items] { Q_EMIT folderSize(url, bytes, items, false); }, Qt::QueuedConnection);
        }
        QMetaObject::invokeMethod(this, [this, url, bytes, items] { Q_EMIT folderSize(url, bytes, items, true); }, Qt::QueuedConnection);
    });
    connect(t, &QThread::finished, t, &QObject::deleteLater);
    t->start();
}

bool FileOps::setReadOnly(const QUrl &url, bool readOnly)
{
    QFile f(url.toLocalFile());
    QFileDevice::Permissions p = f.permissions();
    const QFileDevice::Permissions write = QFileDevice::WriteOwner | QFileDevice::WriteUser;
    p = readOnly ? (p & ~(write | QFileDevice::WriteGroup | QFileDevice::WriteOther)) : (p | write);
    return f.setPermissions(p);
}

void FileOps::copyText(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}

void FileOps::mount(const QUrl &device)
{
    const QString dev = device.path();
    begin(tr("Ouverture de l'appareil"));
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus st) {
        const QString at = devices::parseMountedAt(QString::fromUtf8(p->readAllStandardOutput()));
        const bool ok = st == QProcess::NormalExit && code == 0 && !at.isEmpty();
        finish(ok, tr("Impossible d'ouvrir cet appareil (format non reconnu, ou retiré trop tôt)."));
        if (ok)
            Q_EMIT mounted(QUrl::fromLocalFile(at));
        p->deleteLater();
    });
    p->start(QStringLiteral("udisksctl"), {QStringLiteral("mount"), QStringLiteral("-b"), dev});
}

QString FileOps::normalizeAddress(const QString &text, const QString &user) { return gvfs::normalizeAddress(text, user); }

void FileOps::mountRemote(const QString &uri, const QString &password, const QString &domain)
{
    const bool phone = gvfs::kindOf(uri) == QLatin1String("phone");
    begin(phone ? tr("Ouverture du téléphone") : tr("Connexion au serveur"));
    // Ouvre le dossier local que gvfs expose pour cet emplacement.
    auto openLocal = [this, uri]() {
        QProcess info;
        info.start(QStringLiteral("gio"), {QStringLiteral("info"), uri});
        info.waitForFinished(5000);
        const QString local = gvfs::parseLocalPath(QString::fromUtf8(info.readAllStandardOutput()));
        if (local.isEmpty())
            return false;
        Q_EMIT mounted(QUrl::fromLocalFile(local));
        return true;
    };
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [=](int code, QProcess::ExitStatus st) {
        const QString out = QString::fromUtf8(p->readAllStandardOutput() + p->readAllStandardError());
        p->deleteLater();
        // Déjà monté : gio répond par une erreur, mais le dossier est là.
        const bool ok = (st == QProcess::NormalExit && code == 0) || out.contains(QLatin1String("already mounted"), Qt::CaseInsensitive);
        if (ok && openLocal()) {
            finish(true, {});
            return;
        }
        if (!phone && (out.contains(QLatin1String("assword")) || out.contains(QLatin1String("denied"), Qt::CaseInsensitive))) {
            finish(true, {});
            Q_EMIT credentialsNeeded(uri, password.isEmpty() ? QString() : tr("Nom d'utilisateur ou mot de passe incorrect."));
            return;
        }
        finish(false, phone ? tr("Impossible d'ouvrir le téléphone : déverrouillez-le et choisissez « Transfert de fichiers » dans la notification USB.")
                            : tr("Impossible de joindre ce serveur. Vérifiez l'adresse et que vous êtes sur le même réseau."));
    });
    p->start(QStringLiteral("gio"), {QStringLiteral("mount"), uri});
    // gio pose ses questions sur l'entrée standard : réponses données d'avance, ou fin immédiate
    // (sans mot de passe, la question reste sans réponse et gio échoue : on le demande alors).
    if (!password.isEmpty())
        p->write(gvfs::mountAnswers(uri, password, domain));
    p->closeWriteChannel();
}

void FileOps::eject(const QUrl &mountPoint)
{
    const QString path = mountPoint.toLocalFile();
    // Téléphone ou partage réseau (gvfs) : « gio mount -u » accepte l'adresse ou le dossier local.
    if (mountPoint.scheme() == QLatin1String("gvfs") || path.contains(QLatin1String("/gvfs/"))) {
        const QString target = mountPoint.scheme() == QLatin1String("gvfs") ? mountPoint.toString().mid(5) : path;
        begin(tr("Éjection"));
        auto *p = new QProcess(this);
        connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus st) {
            const bool ok = st == QProcess::NormalExit && code == 0;
            finish(ok, tr("Cet emplacement est encore utilisé : fermez les fichiers ouverts dessus, puis réessayez."));
            if (ok)
                Q_EMIT ejected(QString());
            p->deleteLater();
        });
        p->start(QStringLiteral("gio"), {QStringLiteral("mount"), QStringLiteral("-u"), target});
        return;
    }
    QProcess findmnt;
    findmnt.start(QStringLiteral("findmnt"), {QStringLiteral("-n"), QStringLiteral("-o"), QStringLiteral("SOURCE"), QStringLiteral("--target"), path});
    findmnt.waitForFinished(2000);
    const QString dev = QString::fromUtf8(findmnt.readAllStandardOutput()).trimmed();
    if (dev.isEmpty())
        return;
    begin(tr("Éjection"));
    auto *p = new QProcess(this);
    const QString name = QFileInfo(path).fileName();
    connect(p, &QProcess::finished, this, [this, p, name](int code, QProcess::ExitStatus st) {
        const bool ok = st == QProcess::NormalExit && code == 0;
        finish(ok, tr("« %1 » est encore utilisé : fermez les fichiers ouverts dessus, puis réessayez.").arg(name));
        if (ok)
            Q_EMIT ejected(name);
        p->deleteLater();
    });
    p->start(QStringLiteral("udisksctl"), {QStringLiteral("unmount"), QStringLiteral("-b"), dev});
}

QString FileOps::compress(const QList<QUrl> &urls, const QUrl &dir)
{
    if (urls.isEmpty() || !dir.isLocalFile())
        return {};
    const QDir d(dir.toLocalFile());
    QStringList names;
    for (const QUrl &u : urls)
        if (u.isLocalFile())
            names << QFileInfo(u.toLocalFile()).fileName();
    if (names.isEmpty())
        return {};
    const QString base = names.size() == 1 ? QFileInfo(names.first()).completeBaseName() : tr("Archive");
    const QString zip = uniqueName((base.isEmpty() ? names.first() : base) + QStringLiteral(".zip"), [&d](const QString &n) { return d.exists(n); });
    begin(tr("Compression en « %1 »").arg(zip));
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus st) {
        finish(st == QProcess::NormalExit && code == 0, tr("La compression a échoué."));
        p->deleteLater();
    });
    // -a : format choisi d'après l'extension (.zip).
    p->start(QStringLiteral("bsdtar"), QStringList{QStringLiteral("-a"), QStringLiteral("-cf"), d.filePath(zip), QStringLiteral("-C"), d.absolutePath(), QStringLiteral("--")} + names);
    if (!p->waitForStarted(3000)) {
        finish(false, tr("L'outil d'archives (bsdtar) est absent : installez le paquet libarchive-tools."));
        p->deleteLater();
        return {};
    }
    return zip;
}

void FileOps::open(const QUrl &url)
{
#ifdef VINX_HAVE_KIO
    auto *job = new KIO::OpenUrlJob(url);
    // Type inconnu : boîte « Ouvrir avec » ; fichier exécutable : confirmation.
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->setRunExecutables(false);
    job->start();
#else
    QDesktopServices::openUrl(url);
#endif
}

void FileOps::openTerminal(const QUrl &dir)
{
    const QString path = dir.isLocalFile() ? dir.toLocalFile() : QDir::homePath();
    for (const char *term : {"vinx-terminal", "konsole", "x-terminal-emulator", "gnome-terminal", "xterm"}) {
        if (QProcess::startDetached(QString::fromLatin1(term), {}, path))
            return;
    }
    Q_EMIT failed(tr("Aucun terminal n'est installé."));
}

void FileOps::setClipboard(const QList<QUrl> &urls, bool cut)
{
    auto *data = new QMimeData;
    data->setUrls(urls);
    QStringList paths;
    for (const QUrl &u : urls)
        paths.append(u.isLocalFile() ? u.toLocalFile() : u.toString());
    data->setText(paths.join(QLatin1Char('\n')));
    data->setData(kCutMime, cut ? "1" : "0");
    QGuiApplication::clipboard()->setMimeData(data);
}

bool FileOps::canPaste() const
{
    const QMimeData *d = QGuiApplication::clipboard() ? QGuiApplication::clipboard()->mimeData() : nullptr;
    return d && d->hasUrls();
}

QList<QUrl> FileOps::clipboardUrls() const
{
    const QMimeData *d = QGuiApplication::clipboard()->mimeData();
    return d && d->hasUrls() ? d->urls() : QList<QUrl>();
}

bool FileOps::clipboardIsCut() const
{
    const QMimeData *d = QGuiApplication::clipboard()->mimeData();
    return d && d->data(kCutMime) == "1";
}

void FileOps::paste(const QUrl &destDir, int conflict)
{
    const QList<QUrl> urls = clipboardUrls();
    if (urls.isEmpty())
        return;
    if (clipboardIsCut()) {
        move(urls, destDir, conflict);
        QGuiApplication::clipboard()->clear();
    } else {
        copy(urls, destDir, conflict);
    }
}

QString FileOps::previewText(const QString &path) const { return quickLookText(path); }
int FileOps::pdfPages(const QString &path) const { return QuickLookProvider::pageCount(path); }
