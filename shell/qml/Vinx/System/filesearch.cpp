#include "filesearch.h"

#include <QDesktopServices>
#include <QDirIterator>
#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>
#include <QXmlStreamReader>
#include <QFile>
#include <QDir>
#include <algorithm>

namespace {
constexpr int kMaxFiles = 20000;
}

FileSearch::FileSearch(QObject *parent)
    : QObject(parent)
{
}

QString FileSearch::fold(const QString &s)
{
    QString out;
    out.reserve(s.size());
    for (const QChar c : s.normalized(QString::NormalizationForm_D))
        if (c.category() != QChar::Mark_NonSpacing)
            out.append(c.toLower());
    return out;
}

void FileSearch::refresh()
{
    if (m_built.isValid() && m_built.secsTo(QDateTime::currentDateTime()) < 60)
        return;
    m_paths.clear();
    m_folded.clear();
    const QList<QStandardPaths::StandardLocation> roots = {
        QStandardPaths::DocumentsLocation, QStandardPaths::DesktopLocation, QStandardPaths::DownloadLocation,
        QStandardPaths::PicturesLocation, QStandardPaths::MusicLocation, QStandardPaths::MoviesLocation};
    const QString home = QStandardPaths::writableLocation(QStandardPaths::HomeLocation);
    for (const auto loc : roots) {
        const QString root = QStandardPaths::writableLocation(loc);
        if (root.isEmpty() || root == home)
            continue;   // ne jamais indexer tout le dossier personnel
        QDirIterator it(root, QDir::Files | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        while (it.hasNext() && m_paths.size() < kMaxFiles) {
            const QString path = it.next();
            if (path.contains(QLatin1String("/.")))
                continue;   // fichiers et dossiers cachés
            m_paths.append(path);
            m_folded.append(fold(it.fileName()));
        }
    }
    m_built = QDateTime::currentDateTime();
}

QVariantList FileSearch::search(const QString &query, int limit)
{
    const QString q = fold(query.trimmed());
    if (q.size() < 2)
        return {};
    refresh();
    QVariantList out;
    for (int i = 0; i < m_paths.size() && out.size() < limit; ++i) {
        if (!m_folded.at(i).contains(q))
            continue;
        const QFileInfo fi(m_paths.at(i));
        out.append(QVariantMap{{QStringLiteral("name"), fi.fileName()}, {QStringLiteral("path"), fi.absoluteFilePath()},
                               {QStringLiteral("folder"), fi.dir().dirName()}});
    }
    return out;
}

bool FileSearch::open(const QString &path) const
{
    return QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

bool FileSearch::openUrl(const QString &url) const
{
    return QDesktopServices::openUrl(QUrl(url));
}

QList<QPair<QString, qint64>> FileSearch::parseRecent(const QByteArray &xbel)
{
    QList<QPair<QString, qint64>> out;
    QXmlStreamReader xml(xbel);
    while (!xml.atEnd()) {
        if (xml.readNext() != QXmlStreamReader::StartElement || xml.name() != QLatin1String("bookmark"))
            continue;
        const QUrl url(xml.attributes().value(QLatin1String("href")).toString());
        if (!url.isLocalFile())
            continue;
        QString when = xml.attributes().value(QLatin1String("visited")).toString();
        if (when.isEmpty())
            when = xml.attributes().value(QLatin1String("modified")).toString();
        const QDateTime t = QDateTime::fromString(when, Qt::ISODateWithMs).isValid() ? QDateTime::fromString(when, Qt::ISODateWithMs)
                                                                                      : QDateTime::fromString(when, Qt::ISODate);
        out.append({url.toLocalFile(), t.isValid() ? t.toMSecsSinceEpoch() : 0});
    }
    std::stable_sort(out.begin(), out.end(), [](const auto &a, const auto &b) { return a.second > b.second; });
    return out;
}

static QList<QPair<QString, qint64>> readRecent()
{
    QFile f(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/recently-used.xbel"));
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return FileSearch::parseRecent(f.readAll());
}

QVariantList FileSearch::recentFiles(int limit) const
{
    QVariantList out;
    QStringList seen;
    for (const auto &[path, time] : readRecent()) {
        if (out.size() >= limit)
            break;
        const QFileInfo fi(path);
        if (seen.contains(path) || !fi.isFile())
            continue;
        seen << path;
        out.append(QVariantMap{{QStringLiteral("name"), fi.fileName()}, {QStringLiteral("path"), path},
                               {QStringLiteral("folder"), QDir::home().relativeFilePath(fi.absolutePath())}, {QStringLiteral("time"), time}});
    }
    return out;
}

QVariantList FileSearch::recentFolders(int limit) const
{
    QVariantList out;
    QStringList seen;
    const QString home = QDir::homePath();
    for (const auto &entry : readRecent()) {
        if (out.size() >= limit)
            break;
        const QFileInfo fi(entry.first);
        const QString dir = fi.isDir() ? fi.absoluteFilePath() : fi.absolutePath();
        if (seen.contains(dir) || dir == home || !QFileInfo(dir).isDir())
            continue;
        seen << dir;
        out.append(QVariantMap{{QStringLiteral("name"), QFileInfo(dir).fileName()}, {QStringLiteral("path"), dir}});
    }
    return out;
}
