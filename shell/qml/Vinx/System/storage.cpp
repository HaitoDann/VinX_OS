#include "storage.h"
#include "storagescan.h"

#include <QDir>
#include <QLocale>
#include <QProcess>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QThread>

namespace {
struct ScanResult {
    QVariantList categories, oldDownloads, duplicates, largeFiles;
    qint64 trashBytes = 0, packagesBytes = 0;
    int trashCount = 0;
};

QString location(QStandardPaths::StandardLocation l)
{
    const QString p = QStandardPaths::writableLocation(l);
    // Dossier absent : Qt renvoie le dossier personnel, qu'il ne faut pas compter deux fois.
    return p == QDir::homePath() || !QFileInfo(p).isDir() ? QString() : p;
}

qint64 installedPackagesBytes()
{
    QProcess p;
    p.start(QStringLiteral("dpkg-query"), {QStringLiteral("-W"), QStringLiteral("-f=${Installed-Size}\\n")});
    if (!p.waitForFinished(15000))
        return 0;
    qint64 kib = 0;
    for (const QByteArray &l : p.readAllStandardOutput().split('\n'))
        kib += l.trimmed().toLongLong();
    return kib * 1024;
}

ScanResult scan(qint64 used)
{
    ScanResult r;
    const QString home = QDir::homePath();
    const auto size = [](const QString &p) { return p.isEmpty() ? qint64(0) : storagescan::dirSize(p); };
    const qint64 docs = size(location(QStandardPaths::DocumentsLocation)) + size(location(QStandardPaths::DesktopLocation));
    const qint64 images = size(location(QStandardPaths::PicturesLocation));
    const qint64 media = size(location(QStandardPaths::MusicLocation)) + size(location(QStandardPaths::MoviesLocation));
    const qint64 downloads = size(location(QStandardPaths::DownloadLocation));
    const qint64 apps = installedPackagesBytes() + storagescan::dirSize(QStringLiteral("/var/lib/flatpak"))
                        + storagescan::dirSize(home + QStringLiteral("/.local/share/flatpak"));
    const qint64 rest = qMax<qint64>(0, used - docs - images - media - downloads - apps);
    const auto cat = [](const char *id, const QString &name, qint64 b) {
        return QVariantMap{{QStringLiteral("id"), QString::fromLatin1(id)}, {QStringLiteral("name"), name}, {QStringLiteral("bytes"), b}};
    };
    r.categories = {cat("documents", QObject::tr("Documents"), docs), cat("images", QObject::tr("Images"), images),
                    cat("media", QObject::tr("Musique et vidéos"), media), cat("downloads", QObject::tr("Téléchargements"), downloads),
                    cat("apps", QObject::tr("Applications"), apps), cat("system", QObject::tr("Système et autres"), rest)};

    const QString trash = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files");
    r.trashBytes = storagescan::dirSize(trash);
    r.trashCount = int(QDir(trash).entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden).size());

    const QString dl = location(QStandardPaths::DownloadLocation);
    if (!dl.isEmpty())
        r.oldDownloads = storagescan::olderThan(storagescan::listFiles(dl), 90);

    // Doublons et gros fichiers : dossier personnel hors dossiers cachés, fichiers d'au moins 1 Mo.
    const auto files = storagescan::listFiles(home, 1024 * 1024);
    r.duplicates = storagescan::duplicates(files);
    r.largeFiles = storagescan::largeFiles(files, 500LL * 1024 * 1024);

    for (const QFileInfo &f : QDir(QStringLiteral("/var/cache/apt/archives")).entryInfoList({QStringLiteral("*.deb")}, QDir::Files))
        r.packagesBytes += f.size();
    return r;
}
} // namespace

Storage::Storage(QObject *parent) : QObject(parent) {}

QVariantMap Storage::disk() const
{
    const QStorageInfo s(QDir::homePath());
    return {{QStringLiteral("total"), s.bytesTotal()}, {QStringLiteral("free"), s.bytesAvailable()},
            {QStringLiteral("used"), s.bytesTotal() - s.bytesAvailable()}};
}

qint64 Storage::sizeOf(const QVariantList &items) { return storagescan::sizeOf(items); }
qint64 Storage::duplicateWaste(const QVariantList &groups) { return storagescan::duplicateWaste(groups); }
QString Storage::formatSize(qint64 bytes) { return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeTraditionalFormat); }

void Storage::refresh()
{
    if (m_scanning)
        return;
    m_scanning = true;
    Q_EMIT changed();
    if (qEnvironmentVariableIntValue("VINX_STORAGE_DEMO") == 1) {   // captures d'écran
        const qint64 G = 1024LL * 1024 * 1024;
        auto cat = [](const char *id, const QString &n, qint64 b) { return QVariantMap{{"id", QString::fromLatin1(id)}, {"name", n}, {"bytes", b}}; };
        m_categories = {cat("documents", tr("Documents"), 52 * G), cat("images", tr("Images"), 34 * G), cat("media", tr("Musique et vidéos"), 26 * G),
                        cat("downloads", tr("Téléchargements"), 12 * G), cat("apps", tr("Applications"), 19 * G), cat("system", tr("Système et autres"), 43 * G)};
        m_trashBytes = 3.2 * G; m_trashCount = 214; m_packagesBytes = 2.6 * G;
        auto f = [](const QString &n, qint64 s) { return QVariantMap{{"path", "/home/demo/" + n}, {"name", n}, {"size", s}}; };
        m_oldDownloads = {f("debian-13.iso", 4 * G), f("Facture 2025.pdf", G / 2), f("Photos.zip", 1.3 * G)};
        m_duplicates = {QVariantMap{{"size", 0.55 * G}, {"paths", QStringList{"/home/demo/Vidéos/Mariage.mp4", "/home/demo/Téléchargements/Mariage.mp4"}}}};
        m_largeFiles = {f("Vidéos/Mariage.mp4", 5.5 * G), f("VirtualBox/Windows.vdi", 3.9 * G)};
        m_scanning = false; m_scanned = true;
        Q_EMIT changed();
        return;
    }
    const qint64 used = disk().value(QStringLiteral("used")).toLongLong();
    QThread *t = QThread::create([this, used] {
        const ScanResult r = scan(used);
        QMetaObject::invokeMethod(this, [this, r] {
            m_categories = r.categories;
            m_oldDownloads = r.oldDownloads;
            m_duplicates = r.duplicates;
            m_largeFiles = r.largeFiles;
            m_trashBytes = r.trashBytes;
            m_trashCount = r.trashCount;
            m_packagesBytes = r.packagesBytes;
            m_scanning = false;
            m_scanned = true;
            Q_EMIT changed();
        }, Qt::QueuedConnection);
    });
    connect(t, &QThread::finished, t, &QObject::deleteLater);
    t->start();
}

void Storage::runAfter(const QString &program, const QStringList &args)
{
    m_cleaning = true;
    Q_EMIT changed();
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus st) {
        m_cleaning = false;
        if (st != QProcess::NormalExit || code != 0) {
            const QString err = QString::fromUtf8(p->readAllStandardError()).trimmed();
            // pkexec : 126 = fenêtre de mot de passe fermée, ce n'est pas une erreur à signaler.
            if (code != 126)
                Q_EMIT failed(err.isEmpty() ? tr("Le nettoyage a échoué.") : err.section(QLatin1Char('\n'), -1));
        }
        p->deleteLater();
        Q_EMIT changed();
        refresh();
    });
    p->start(program, args);
}

void Storage::emptyTrash() { runAfter(QStringLiteral("gio"), {QStringLiteral("trash"), QStringLiteral("--empty")}); }

void Storage::trashFiles(const QStringList &paths)
{
    if (paths.isEmpty())
        return;
    runAfter(QStringLiteral("gio"), QStringList{QStringLiteral("trash"), QStringLiteral("--")} + paths);
}

void Storage::cleanPackages()
{
    // Runtimes Flatpak de l'utilisateur, puis cache APT et Flatpak système (mot de passe administrateur).
    QProcess::startDetached(QStringLiteral("flatpak"), {QStringLiteral("uninstall"), QStringLiteral("--user"), QStringLiteral("--unused"),
                                                       QStringLiteral("-y"), QStringLiteral("--noninteractive")});
    runAfter(QStringLiteral("pkexec"), {QStringLiteral("vinx-admin"), QStringLiteral("clean-cache")});
}

void Storage::reveal(const QString &path)
{
    // Fichiers : ouvre le dossier et sélectionne le fichier (comme l'aperçu rapide sans l'ouvrir).
    QProcess::startDetached(QStringLiteral("vinx-files"), {QFileInfo(path).absolutePath()});
}
