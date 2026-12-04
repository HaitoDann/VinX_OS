#pragma once

// Analyse du dossier personnel pour Paramètres → Stockage (ADR 0067) : logique testée (tst_storage).
// Doublons (même taille puis même empreinte), gros fichiers, vieux téléchargements, taille d'un dossier.
#include <QCryptographicHash>
#include <QDateTime>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QList>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <algorithm>

namespace storagescan {

struct FileItem {
    QString path;
    qint64 size = 0;
    QDateTime modified;
};

// Fichiers ordinaires sous root, sans les dossiers cachés (.cache, .local…) ni les liens.
inline QList<FileItem> listFiles(const QString &root, qint64 minSize = 0)
{
    QList<FileItem> out;
    QDirIterator it(root, QDir::Files | QDir::NoSymLinks, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        const QFileInfo fi = it.fileInfo();
        if (fi.size() < minSize)
            continue;
        out.append({fi.absoluteFilePath(), fi.size(), fi.lastModified()});
    }
    return out;
}

inline qint64 dirSize(const QString &root, bool hidden = true)
{
    qint64 t = 0;
    QDirIterator it(root, QDir::Files | QDir::NoSymLinks | (hidden ? QDir::Hidden : QDir::Filters()), QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        t += it.fileInfo().size();
    }
    return t;
}

inline QByteArray fileHash(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    QCryptographicHash h(QCryptographicHash::Sha1);
    h.addData(&f);
    return h.result();
}

// Groupes de doublons : [{ size, paths }] triés par place gagnée (taille × (copies − 1)).
inline QVariantList duplicates(const QList<FileItem> &files, int maxGroups = 50)
{
    QHash<qint64, QStringList> bySize;
    for (const FileItem &f : files)
        if (f.size > 0)
            bySize[f.size] << f.path;
    QList<QPair<qint64, QStringList>> groups;
    for (auto it = bySize.cbegin(); it != bySize.cend(); ++it) {
        if (it.value().size() < 2)
            continue;
        QHash<QByteArray, QStringList> byHash;
        for (const QString &p : it.value()) {
            const QByteArray h = fileHash(p);
            if (!h.isEmpty())
                byHash[h] << p;
        }
        for (QStringList same : std::as_const(byHash))
            if (same.size() > 1) {
                same.sort();
                groups.append({it.key(), same});
            }
    }
    std::sort(groups.begin(), groups.end(), [](const auto &a, const auto &b) {
        return a.first * (a.second.size() - 1) > b.first * (b.second.size() - 1);
    });
    QVariantList out;
    for (const auto &[size, paths] : std::as_const(groups)) {
        if (out.size() >= maxGroups)
            break;
        out << QVariantMap{{QStringLiteral("size"), size}, {QStringLiteral("paths"), paths}};
    }
    return out;
}

inline qint64 duplicateWaste(const QVariantList &groups)
{
    qint64 t = 0;
    for (const QVariant &g : groups) {
        const QVariantMap m = g.toMap();
        t += m.value(QStringLiteral("size")).toLongLong() * (m.value(QStringLiteral("paths")).toStringList().size() - 1);
    }
    return t;
}

inline QVariantMap entry(const FileItem &f)
{
    return {{QStringLiteral("path"), f.path}, {QStringLiteral("name"), QFileInfo(f.path).fileName()},
            {QStringLiteral("size"), f.size}, {QStringLiteral("modified"), f.modified}};
}

// Fichiers d'au moins minSize, du plus gros au plus petit.
inline QVariantList largeFiles(QList<FileItem> files, qint64 minSize, int max = 50)
{
    files.erase(std::remove_if(files.begin(), files.end(), [minSize](const FileItem &f) { return f.size < minSize; }), files.end());
    std::sort(files.begin(), files.end(), [](const FileItem &a, const FileItem &b) { return a.size > b.size; });
    QVariantList out;
    for (const FileItem &f : std::as_const(files)) {
        if (out.size() >= max)
            break;
        out << entry(f);
    }
    return out;
}

// Fichiers non modifiés depuis plus de days jours (dossier Téléchargements).
inline QVariantList olderThan(const QList<FileItem> &files, int days, const QDateTime &now = QDateTime::currentDateTime())
{
    QList<FileItem> old;
    for (const FileItem &f : files)
        if (f.modified.isValid() && f.modified.daysTo(now) > days)
            old << f;
    std::sort(old.begin(), old.end(), [](const FileItem &a, const FileItem &b) { return a.size > b.size; });
    QVariantList out;
    for (const FileItem &f : std::as_const(old))
        out << entry(f);
    return out;
}

inline qint64 sizeOf(const QVariantList &items)
{
    qint64 t = 0;
    for (const QVariant &v : items)
        t += v.toMap().value(QStringLiteral("size")).toLongLong();
    return t;
}

} // namespace storagescan
