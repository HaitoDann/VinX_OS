#include "foldermodel.h"
#include "trashspec.h"
#include "devices.h"
#include "gvfs.h"

#include <QProcess>

#include <QStorageInfo>

#include <QCollator>
#include <QCoreApplication>
#include <QDirIterator>
#include <QPointer>
#include <QSet>
#include <QThreadPool>
#include <QDir>
#include <QLocale>
#include <QStandardPaths>
#include <QStorageInfo>

#ifdef VINX_HAVE_KIO
#include <KCoreDirLister>
#include <KIO/Job>
#include <KFileItem>
#endif

// Comparaison « naturelle » indépendante de la langue : les suites de chiffres sont
// comparées comme des nombres, le reste selon l'ordre alphabétique local sans casse.
static int naturalCompare(const QString &a, const QString &b)
{
    static const QCollator collator = [] {
        QCollator c;
        c.setCaseSensitivity(Qt::CaseInsensitive);
        return c;
    }();
    int i = 0, j = 0;
    while (i < a.size() && j < b.size()) {
        if (a[i].isDigit() && b[j].isDigit()) {
            int si = i, sj = j;
            while (si < a.size() && a[si] == QLatin1Char('0')) ++si;
            while (sj < b.size() && b[sj] == QLatin1Char('0')) ++sj;
            int ei = si, ej = sj;
            while (ei < a.size() && a[ei].isDigit()) ++ei;
            while (ej < b.size() && b[ej].isDigit()) ++ej;
            if (ei - si != ej - sj)
                return (ei - si) < (ej - sj) ? -1 : 1;
            const int c = QStringView(a).mid(si, ei - si).compare(QStringView(b).mid(sj, ej - sj));
            if (c != 0)
                return c;
            i = ei; j = ej;
            continue;
        }
        int ei = i, ej = j;
        while (ei < a.size() && !a[ei].isDigit()) ++ei;
        while (ej < b.size() && !b[ej].isDigit()) ++ej;
        const int c = collator.compare(a.mid(i, ei - i), b.mid(j, ej - j));
        if (c != 0)
            return c;
        i = ei; j = ej;
    }
    return (a.size() - i) - (b.size() - j);
}

bool folderEntryLessThan(const FolderEntry &a, const FolderEntry &b)
{
    if (a.isDir != b.isDir)
        return a.isDir;
    const int c = naturalCompare(a.name, b.name);
    return c != 0 ? c < 0 : a.name < b.name;
}

bool folderEntrySortLess(const FolderEntry &a, const FolderEntry &b, const QString &key, bool descending)
{
    if (a.isDir != b.isDir)
        return a.isDir;
    int c = 0;
    if (key == QLatin1String("modified"))
        c = a.modified < b.modified ? -1 : (b.modified < a.modified ? 1 : 0);
    else if (key == QLatin1String("size") && !a.isDir)
        c = a.size < b.size ? -1 : (b.size < a.size ? 1 : 0);
    else if (key == QLatin1String("type") && !a.isDir)
        c = QString::compare(a.mimeType, b.mimeType);
    if (c == 0)
        c = naturalCompare(a.name, b.name);
    if (c == 0)
        c = QString::compare(a.name, b.name);
    return descending ? c > 0 : c < 0;
}

QList<FolderEntry> listLocalFolder(const QString &path, bool *ok)
{
    QList<FolderEntry> list;
    const QDir dir(path);
    *ok = dir.exists() && dir.isReadable();
    if (!*ok)
        return list;
    QDirIterator it(path, QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
    while (it.hasNext()) {
        it.next();
        list.append(FolderEntry::fromFileInfo(it.fileInfo()));
    }
    return list;
}

QVariantList FolderModel::subfolders(const QUrl &url, bool showHidden)
{
    QVariantList out;
    if (!url.isLocalFile())
        return out;
    QDir dir(url.toLocalFile());
    QDir::Filters f = QDir::Dirs | QDir::NoDotAndDotDot;
    if (showHidden)
        f |= QDir::Hidden;
    QStringList names = dir.entryList(f);
    std::sort(names.begin(), names.end(), [](const QString &a, const QString &b) { return naturalCompare(a, b) < 0; });
    for (const QString &n : std::as_const(names)) {
        if (!showHidden && n.startsWith(QLatin1Char('.')))
            continue;
        const QString path = dir.absoluteFilePath(n);
        // « a des sous-dossiers » : un seul élément lu, pour garder l'arborescence rapide.
        QDirIterator sub(path, f);
        bool has = false;
        while (sub.hasNext()) {
            sub.next();
            if (showHidden || !sub.fileName().startsWith(QLatin1Char('.'))) { has = true; break; }
        }
        out.append(QVariantMap{{QStringLiteral("name"), n}, {QStringLiteral("url"), QUrl::fromLocalFile(path)},
                               {QStringLiteral("hasChildren"), has}});
    }
    return out;
}

FolderModel::FolderModel(QObject *parent)
    : QAbstractListModel(parent)
{
#ifdef VINX_HAVE_KIO
    m_lister = new KCoreDirLister(this);
    m_lister->setAutoErrorHandlingEnabled(false);
    auto reload = [this] {
        static const QMimeDatabase db;
        QList<FolderEntry> list;
        const KFileItemList items = m_lister->items();
        list.reserve(items.size());
        for (const KFileItem &it : items) {
            FolderEntry e;
            e.name = it.text();
            e.url = it.url();
            e.isDir = it.isDir();
            e.hidden = it.isHidden();
            e.size = e.isDir ? 0 : qint64(it.size());
            e.modified = it.time(KFileItem::ModificationTime);
            e.mimeType = it.mimetype();
            e.iconName = it.iconName();
            list.append(e);
        }
        setEntries(list);
    };
    connect(m_lister, &KCoreDirLister::itemsAdded, this, reload);
    connect(m_lister, &KCoreDirLister::itemsDeleted, this, reload);
    connect(m_lister, &KCoreDirLister::refreshItems, this, reload);
    connect(m_lister, &KCoreDirLister::clear, this, [this] { setEntries({}); });
    connect(m_lister, &KCoreDirLister::started, this, [this] { setLoading(true); });
    connect(m_lister, &KCoreDirLister::completed, this, [this, reload] { reload(); setLoading(false); });
    connect(m_lister, &KCoreDirLister::canceled, this, [this] { setLoading(false); });
    connect(m_lister, &KCoreDirLister::jobError, this, [this](KIO::Job *job) { setError(job->errorString()); setLoading(false); });
#else
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { listLocal(); });
#endif
}

FolderModel::~FolderModel() = default;

bool FolderModel::recursiveActive() const
{
    return m_recursive && !m_filter.isEmpty() && m_url.isLocalFile();
}

void FolderModel::setRecursive(bool r)
{
    if (r == m_recursive)
        return;
    m_recursive = r;
    Q_EMIT recursiveChanged();
    applyFilter();
}

// Recherche dans toute l'arborescence du dossier, dans un fil à part ; au plus 1 000 résultats.
// Le nom affiché dans la liste est le chemin relatif (unique), « displayName » le nom seul.
void FolderModel::startSearch()
{
    const quint64 gen = ++m_searchGeneration;
    const QString root = m_url.toLocalFile();
    const QString needle = m_filter;
    const bool hidden = m_showHidden;
    QPointer<FolderModel> self(this);
    if (!m_searching) { m_searching = true; Q_EMIT searchingChanged(); }
    QThreadPool::globalInstance()->start([self, gen, root, needle, hidden] {
        QList<FolderEntry> found;
        QDir::Filters f = QDir::AllEntries | QDir::NoDotAndDotDot;
        if (hidden)
            f |= QDir::Hidden;
        QDirIterator it(root, f, QDirIterator::Subdirectories);
        const QDir base(root);
        int seen = 0;
        while (it.hasNext() && found.size() < 1000 && ++seen < 300000) {
            it.next();
            const QFileInfo fi = it.fileInfo();
            const QString rel = base.relativeFilePath(fi.absoluteFilePath());
            if (!hidden && (rel.startsWith(QLatin1Char('.')) || rel.contains(QLatin1String("/."))))
                continue;
            if (!fi.fileName().contains(needle, Qt::CaseInsensitive))
                continue;
            FolderEntry e = FolderEntry::fromFileInfo(fi);
            e.name = rel;
            e.location = QFileInfo(rel).path() == QLatin1String(".") ? QString() : QFileInfo(rel).path();
            if (e.location.isEmpty())
                e.location = QStringLiteral("./");
            found.append(e);
            if (self.isNull())
                return;
        }
        QMetaObject::invokeMethod(qApp, [self, gen, found = std::move(found)]() mutable {
            if (!self || gen != self->m_searchGeneration)
                return;
            self->sortEntries(found);
            self->beginResetModel();
            self->m_visible = found;
            self->endResetModel();
            self->m_searching = false;
            Q_EMIT self->searchingChanged();
            Q_EMIT self->countChanged();
            Q_EMIT self->entriesUpdated();
        }, Qt::QueuedConnection);
    });
}

int FolderModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_visible.size());
}

QVariant FolderModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_visible.size())
        return {};
    const FolderEntry &e = m_visible.at(index.row());
    switch (role) {
    case NameRole: return e.name;
    case UrlRole: return e.url;
    case PathRole: return e.url.isLocalFile() ? e.url.toLocalFile() : e.url.toDisplayString();
    case IsDirRole: return e.isDir;
    case SizeRole: return e.size;
    case SizeTextRole: return e.isDir ? QString() : formatSize(e.size);
    case ModifiedRole: return e.modified;
    case MimeTypeRole: return e.mimeType;
    case IconNameRole: return e.iconName;
    case LocationRole: return e.location;
    case DisplayNameRole: return e.location.isEmpty() ? e.name : e.url.fileName();
    case IsImageRole: return e.url.isLocalFile() && e.mimeType.startsWith(QLatin1String("image/")) && e.size < 40 * 1024 * 1024;
    }
    return {};
}

QHash<int, QByteArray> FolderModel::roleNames() const
{
    return {{NameRole, "name"}, {UrlRole, "url"}, {PathRole, "path"}, {IsDirRole, "isDir"}, {SizeRole, "size"},
            {SizeTextRole, "sizeText"}, {ModifiedRole, "modified"}, {MimeTypeRole, "mimeType"},
            {IconNameRole, "iconName"}, {IsImageRole, "isImage"}, {LocationRole, "location"}, {DisplayNameRole, "displayName"}};
}

void FolderModel::setUrl(const QUrl &url)
{
    const QUrl u = url.adjusted(QUrl::StripTrailingSlash | QUrl::NormalizePathSegments);
    const QUrl clean = u.path().isEmpty() && u.scheme() == QLatin1String("file") ? QUrl::fromLocalFile(QStringLiteral("/")) : u;
    if (clean == m_url)
        return;
    m_url = clean;
    Q_EMIT urlChanged();
    refresh();
}

void FolderModel::setShowHidden(bool v)
{
    if (v == m_showHidden)
        return;
    m_showHidden = v;
    Q_EMIT showHiddenChanged();
    applyFilter();
}

void FolderModel::setFilter(const QString &f)
{
    if (f == m_filter)
        return;
    m_filter = f;
    Q_EMIT filterChanged();
    applyFilter();
}

void FolderModel::refresh()
{
    setError({});
    if (!m_url.isValid())
        return;
#ifdef VINX_HAVE_KIO
    m_lister->openUrl(m_url);
#else
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    if (m_url.isLocalFile())
        m_watcher.addPath(m_url.toLocalFile());
    else if (m_url.scheme() == QLatin1String("trash")) {
        QDir().mkpath(trashspec::homeTrash() + QStringLiteral("/files"));
        m_watcher.addPath(trashspec::homeTrash() + QStringLiteral("/files"));
    }
    listLocal();
#endif
}

void FolderModel::listLocal()
{
    // Corbeille (ADR 0054) : éléments de Trash/files, adresses « trash:/nom ».
    if (m_url.scheme() == QLatin1String("trash")) {
        QList<FolderEntry> list;
        for (const trashspec::Item &it : trashspec::list()) {
            FolderEntry e = FolderEntry::fromFileInfo(QFileInfo(it.filesPath));
            e.url = QUrl(QStringLiteral("trash:/") + QString::fromUtf8(QUrl::toPercentEncoding(it.name)));
            e.hidden = false;
            if (it.deleted.isValid())
                e.modified = it.deleted;
            list.append(e);
        }
        setEntries(list);
        return;
    }
    if (!m_url.isLocalFile()) {
        setEntries({});
        setError(tr("Cet emplacement nécessite les bibliothèques KDE (KIO)."));
        return;
    }
    // Lecture dans un fil à part (gros dossiers, disques lents) : la fenêtre ne se fige plus.
    // Seule la dernière lecture demandée est prise en compte.
    const quint64 gen = ++m_generation;
    const QString path = m_url.toLocalFile();
    QPointer<FolderModel> self(this);
    setLoading(true);
    QThreadPool::globalInstance()->start([self, gen, path] {
        bool ok = false;
        QList<FolderEntry> list = listLocalFolder(path, &ok);
        QMetaObject::invokeMethod(qApp, [self, gen, ok, list = std::move(list)]() mutable {
            if (!self || gen != self->m_generation)
                return;
            self->setLoading(false);
            if (!ok) {
                self->setEntries({});
                self->setError(FolderModel::tr("Impossible d'ouvrir ce dossier."));
                return;
            }
            self->setEntries(std::move(list));
        }, Qt::QueuedConnection);
    });
}

void FolderModel::sortEntries(QList<FolderEntry> &entries) const
{
    const QString key = m_sortKey;
    const bool desc = m_sortDescending;
    std::sort(entries.begin(), entries.end(), [&](const FolderEntry &a, const FolderEntry &b) { return folderEntrySortLess(a, b, key, desc); });
}

void FolderModel::setEntries(QList<FolderEntry> entries)
{
    sortEntries(entries);
    m_all = entries;
    applyFilter();
}

void FolderModel::setSortKey(const QString &k)
{
    const QString key = (k == QLatin1String("modified") || k == QLatin1String("size") || k == QLatin1String("type")) ? k : QStringLiteral("name");
    if (key == m_sortKey)
        return;
    m_sortKey = key;
    Q_EMIT sortChanged();
    setEntries(m_all);
}

void FolderModel::setSortDescending(bool d)
{
    if (d == m_sortDescending)
        return;
    m_sortDescending = d;
    Q_EMIT sortChanged();
    setEntries(m_all);
}

static bool sameEntry(const FolderEntry &a, const FolderEntry &b)
{
    return a.name == b.name && a.size == b.size && a.modified == b.modified && a.mimeType == b.mimeType
        && a.iconName == b.iconName && a.isDir == b.isDir;
}

void FolderModel::applyFilter()
{
    if (recursiveActive()) {
        // Recherche dans les sous-dossiers : lancée après une courte pause de frappe.
        if (!m_searchDelay) {
            m_searchDelay = new QTimer(this);
            m_searchDelay->setSingleShot(true);
            m_searchDelay->setInterval(220);
            connect(m_searchDelay, &QTimer::timeout, this, &FolderModel::startSearch);
        }
        m_searchDelay->start();
        return;
    }
    if (m_searching) { ++m_searchGeneration; m_searching = false; Q_EMIT searchingChanged(); }
    QList<FolderEntry> visible;
    int hidden = 0;
    for (const FolderEntry &e : std::as_const(m_all)) {
        if (e.hidden)
            ++hidden;
        if (e.hidden && !m_showHidden)
            continue;
        if (!m_filter.isEmpty() && !e.name.contains(m_filter, Qt::CaseInsensitive))
            continue;
        visible.append(e);
    }
    const int before = count();
    const bool hiddenChanged = hidden != m_hiddenCount;
    m_hiddenCount = hidden;

    // Mise à jour fine (un fichier ajouté pendant un téléchargement) : lignes retirées, ajoutées ou
    // modifiées seulement, pour garder sélection et défilement. Réinitialisation complète quand
    // l'ordre change ou que presque tout change (changement de dossier).
    QSet<QUrl> newUrls, oldUrls;
    for (const FolderEntry &e : std::as_const(visible)) newUrls.insert(e.url);
    for (const FolderEntry &e : std::as_const(m_visible)) oldUrls.insert(e.url);
    int common = 0;
    for (const QUrl &u : std::as_const(newUrls)) common += oldUrls.contains(u) ? 1 : 0;
    bool incremental = !m_visible.isEmpty() && common * 2 >= m_visible.size();
    if (incremental) {
        // Les éléments communs doivent rester dans le même ordre relatif.
        QList<QUrl> a, b;
        for (const FolderEntry &e : std::as_const(m_visible)) if (newUrls.contains(e.url)) a.append(e.url);
        for (const FolderEntry &e : std::as_const(visible)) if (oldUrls.contains(e.url)) b.append(e.url);
        incremental = a == b;
    }
    if (!incremental) {
        beginResetModel();
        m_visible = visible;
        endResetModel();
    } else {
        for (int i = int(m_visible.size()) - 1; i >= 0; --i) {
            if (!newUrls.contains(m_visible.at(i).url)) {
                beginRemoveRows({}, i, i);
                m_visible.removeAt(i);
                endRemoveRows();
            }
        }
        for (int i = 0; i < visible.size(); ++i) {
            if (i < m_visible.size() && m_visible.at(i).url == visible.at(i).url) {
                if (!sameEntry(m_visible.at(i), visible.at(i))) {
                    m_visible[i] = visible.at(i);
                    Q_EMIT dataChanged(index(i), index(i));
                }
                continue;
            }
            beginInsertRows({}, i, i);
            m_visible.insert(i, visible.at(i));
            endInsertRows();
        }
    }
    if (before != count() || hiddenChanged)
        Q_EMIT countChanged();
    Q_EMIT entriesUpdated();
}

void FolderModel::setLoading(bool v)
{
    if (v != m_loading) {
        m_loading = v;
        Q_EMIT loadingChanged();
    }
}

void FolderModel::setError(const QString &e)
{
    if (e != m_error) {
        m_error = e;
        Q_EMIT errorChanged();
    }
}

QString FolderModel::title() const
{
    if (m_url.scheme() == QLatin1String("trash"))
        return tr("Corbeille");
    if (m_url.scheme() == QLatin1String("remote"))
        return tr("Réseau");
    if (m_url.isLocalFile()) {
        const QString p = m_url.toLocalFile();
        if (p == QDir::homePath())
            return tr("Dossier personnel");
        if (p == QStringLiteral("/"))
            return tr("Système de fichiers");
    }
    const QString name = m_url.fileName();
    return name.isEmpty() ? m_url.toDisplayString() : name;
}

bool FolderModel::canGoUp() const
{
    return parentUrl() != m_url;
}

QUrl FolderModel::parentUrl() const
{
    const QUrl up = m_url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
    if (up.path().isEmpty())
        return m_url.path() == QLatin1String("/") || m_url.path().isEmpty() ? m_url : up.resolved(QUrl(QStringLiteral("/")));
    return up;
}

QVariantMap FolderModel::get(int row) const
{
    QVariantMap m;
    if (row < 0 || row >= m_visible.size())
        return m;
    const QModelIndex i = index(row);
    const auto roles = roleNames();
    for (auto it = roles.cbegin(); it != roles.cend(); ++it)
        m.insert(QString::fromLatin1(it.value()), data(i, it.key()));
    return m;
}

int FolderModel::indexOfName(const QString &name) const
{
    for (int i = 0; i < m_visible.size(); ++i)
        if (m_visible.at(i).name == name)
            return i;
    return -1;
}

QVariantList FolderModel::breadcrumb() const
{
    QVariantList out;
    if (m_url.isLocalFile()) {
        const QString home = QDir::homePath();
        QString p = m_url.toLocalFile();
        QString root = QStringLiteral("/");
        QString rootName = tr("Système");
        if (p == home || p.startsWith(home + QLatin1Char('/'))) {
            root = home;
            rootName = tr("Dossier personnel");
        }
        out.append(QVariantMap{{QStringLiteral("name"), rootName}, {QStringLiteral("url"), QUrl::fromLocalFile(root)}});
        const QString rest = p.mid(root.size());
        QString acc = root;
        for (const QString &part : rest.split(QLatin1Char('/'), Qt::SkipEmptyParts)) {
            acc = acc.endsWith(QLatin1Char('/')) ? acc + part : acc + QLatin1Char('/') + part;
            out.append(QVariantMap{{QStringLiteral("name"), part}, {QStringLiteral("url"), QUrl::fromLocalFile(acc)}});
        }
        return out;
    }
    out.append(QVariantMap{{QStringLiteral("name"), title()}, {QStringLiteral("url"), m_url}});
    return out;
}

QVariantList FolderModel::places()
{
    QVariantList out;
    auto add = [&out](const QString &name, const QUrl &url, const QString &icon, const QString &section) {
        out.append(QVariantMap{{QStringLiteral("name"), name}, {QStringLiteral("url"), url},
                               {QStringLiteral("icon"), icon}, {QStringLiteral("section"), section}});
    };
    auto std = [&](QStandardPaths::StandardLocation loc, const QString &name, const QString &icon) {
        const QString p = QStandardPaths::writableLocation(loc);
        if (!p.isEmpty() && QDir(p).exists() && p != QDir::homePath())
            add(name, QUrl::fromLocalFile(p), icon, tr("Emplacements"));
    };
    add(tr("Dossier personnel"), QUrl::fromLocalFile(QDir::homePath()), QStringLiteral("home"), tr("Emplacements"));
    std(QStandardPaths::DesktopLocation, tr("Bureau"), QStringLiteral("grid"));
    std(QStandardPaths::DocumentsLocation, tr("Documents"), QStringLiteral("doc"));
    std(QStandardPaths::DownloadLocation, tr("Téléchargements"), QStringLiteral("download"));
    std(QStandardPaths::PicturesLocation, tr("Images"), QStringLiteral("image"));
    std(QStandardPaths::MusicLocation, tr("Musique"), QStringLiteral("music"));
    std(QStandardPaths::MoviesLocation, tr("Vidéos"), QStringLiteral("video"));
    add(tr("Corbeille"), QUrl(QStringLiteral("trash:/")), QStringLiteral("trash"), tr("Emplacements"));
    // Téléphones et partages réseau (ADR 0059) par gio/gvfs : montés → dossier local, sinon « gvfs:URI ».
    const bool hasGio = !QStandardPaths::findExecutable(QStringLiteral("gio")).isEmpty();
    QVariantList network;
    if (hasGio) {
        QProcess gio;
        gio.start(QStringLiteral("gio"), {QStringLiteral("mount"), QStringLiteral("-l")});
        QStringList known;
        if (gio.waitForFinished(2000))
            for (const QVariant &v : gvfs::parseMountList(QString::fromUtf8(gio.readAllStandardOutput()))) {
                const QVariantMap d = v.toMap();
                const QString uri = d.value(QStringLiteral("uri")).toString();
                known << uri;
                if (d.value(QStringLiteral("kind")).toString() == QLatin1String("network")) { network << d; continue; }
                add(d.value(QStringLiteral("name")).toString(), QUrl(QStringLiteral("gvfs:") + uri), QStringLiteral("phone"), tr("Appareils"));
                if (d.value(QStringLiteral("mounted")).toBool()) {
                    QVariantMap m = out.last().toMap();
                    m.insert(QStringLiteral("ejectable"), true);
                    out.last() = m;
                }
            }
        // Machines du réseau local annoncées (Avahi/Samba), puis partages montés.
        QProcess list;
        list.start(QStringLiteral("gio"), {QStringLiteral("list"), QStringLiteral("-u"), QStringLiteral("-a"),
                                           QStringLiteral("standard::display-name,standard::target-uri"), QStringLiteral("network:///")});
        if (list.waitForFinished(2000))
            for (const QVariant &v : gvfs::parseNetworkList(QString::fromUtf8(list.readAllStandardOutput())))
                if (!known.contains(v.toMap().value(QStringLiteral("uri")).toString()))
                    network << v;
    } else if (kioAvailable()) {
        add(tr("Réseau"), QUrl(QStringLiteral("remote:/")), QStringLiteral("globe"), tr("Appareils"));
    }
    // Clés USB et disques amovibles pas encore montés (ADR 0054) : montés au clic (« device:/dev/… »).
    QProcess lsblk;
    lsblk.start(QStringLiteral("lsblk"), {QStringLiteral("-J"), QStringLiteral("-o"), QStringLiteral("PATH,LABEL,MOUNTPOINT,RM,HOTPLUG,TYPE,FSTYPE,SIZE")});
    if (lsblk.waitForFinished(2000))
        for (const QVariant &v : devices::parseLsblk(lsblk.readAllStandardOutput())) {
            const QVariantMap d = v.toMap();
            if (!d.value(QStringLiteral("mountpoint")).toString().isEmpty())
                continue;   // monté : listé plus bas avec les volumes
            const QString label = d.value(QStringLiteral("label")).toString();
            add(label.isEmpty() ? tr("Disque de %1").arg(d.value(QStringLiteral("size")).toString()) : label,
                QUrl(QStringLiteral("device:") + d.value(QStringLiteral("path")).toString()), QStringLiteral("drive"), tr("Appareils"));
        }
    // Disques et clés USB montés.
    const auto volumes = QStorageInfo::mountedVolumes();
    for (const QStorageInfo &v : volumes) {
        const QString root = v.rootPath();
        if (!v.isValid() || !v.isReady())
            continue;
        if (!(root.startsWith(QLatin1String("/media/")) || root.startsWith(QLatin1String("/run/media/"))))
            continue;
        const QString name = v.displayName().isEmpty() || v.displayName() == root ? QDir(root).dirName() : v.displayName();
        add(name, QUrl::fromLocalFile(root), QStringLiteral("drive"), tr("Appareils"));
        QVariantMap m = out.last().toMap();
        m.insert(QStringLiteral("ejectable"), true);
        out.last() = m;
    }
    add(tr("Système de fichiers"), QUrl::fromLocalFile(QStringLiteral("/")), QStringLiteral("drive"), tr("Appareils"));
    if (hasGio) {
        for (const QVariant &v : network) {
            const QVariantMap d = v.toMap();
            add(d.value(QStringLiteral("name")).toString(), QUrl(QStringLiteral("gvfs:") + d.value(QStringLiteral("uri")).toString()),
                QStringLiteral("globe"), tr("Réseau"));
            if (d.value(QStringLiteral("mounted")).toBool()) {
                QVariantMap m = out.last().toMap();
                m.insert(QStringLiteral("ejectable"), true);
                out.last() = m;
            }
        }
        add(tr("Serveur…"), QUrl(QStringLiteral("connect:")), QStringLiteral("plus"), tr("Réseau"));
    }
    return out;
}

QUrl FolderModel::urlFromText(const QString &text)
{
    QString t = text.trimmed();
    if (t.startsWith(QLatin1Char('~')))
        t = QDir::homePath() + t.mid(1);
    if (t.startsWith(QLatin1Char('/')))
        return QUrl::fromLocalFile(QDir::cleanPath(t));
    const QUrl u(t);
    return u.scheme().isEmpty() ? QUrl::fromLocalFile(QDir::home().absoluteFilePath(t)) : u;
}

QString FolderModel::homeDiskSummary()
{
    const QStorageInfo info(QDir::homePath());
    if (!info.isValid() || info.bytesTotal() <= 0)
        return {};
    return tr("%1 libres sur %2").arg(formatSize(info.bytesAvailable()), formatSize(info.bytesTotal()));
}

double FolderModel::homeDiskUsage()
{
    const QStorageInfo info(QDir::homePath());
    if (!info.isValid() || info.bytesTotal() <= 0)
        return -1;
    return 1.0 - double(info.bytesAvailable()) / double(info.bytesTotal());
}

QString FolderModel::formatSize(qint64 bytes)
{
    // Unités françaises : octets, Ko, Mo, Go, To (base 1024, comme la plupart des systèmes).
    static const char *units[] = {"Ko", "Mo", "Go", "To"};
    if (bytes < 1024)
        return tr("%n octet(s)", "", int(bytes));
    double v = double(bytes);
    int u = -1;
    while (v >= 1024 && u < 3) { v /= 1024; ++u; }
    return QLocale().toString(v, 'f', v < 10 ? 1 : 0) + QLatin1Char(' ') + QLatin1String(units[u]);
}

bool FolderModel::kioAvailable()
{
#ifdef VINX_HAVE_KIO
    return true;
#else
    return false;
#endif
}
