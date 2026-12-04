#pragma once

#include <QObject>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Paramètres → Stockage (ADR 0067) : occupation du disque et suggestions pour faire de la place.
// Rien n'est supprimé sans action explicite ; les fichiers vont à la corbeille (gio trash).
class Storage : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool scanning READ scanning NOTIFY changed)
    Q_PROPERTY(bool scanned READ scanned NOTIFY changed)
    // { total, used, free } du disque du dossier personnel (octets).
    Q_PROPERTY(QVariantMap disk READ disk NOTIFY changed)
    // [{ id, name, bytes }] : documents, images, musique et vidéos, applications, système et autres.
    Q_PROPERTY(QVariantList categories READ categories NOTIFY changed)
    Q_PROPERTY(qint64 trashBytes READ trashBytes NOTIFY changed)
    Q_PROPERTY(int trashCount READ trashCount NOTIFY changed)
    Q_PROPERTY(QVariantList oldDownloads READ oldDownloads NOTIFY changed)
    Q_PROPERTY(QVariantList duplicates READ duplicates NOTIFY changed)
    Q_PROPERTY(QVariantList largeFiles READ largeFiles NOTIFY changed)
    // Cache des paquets Debian et anciennes versions Flatpak (octets estimés).
    Q_PROPERTY(qint64 packagesBytes READ packagesBytes NOTIFY changed)
    Q_PROPERTY(bool cleaning READ cleaning NOTIFY changed)

public:
    explicit Storage(QObject *parent = nullptr);
    bool scanning() const { return m_scanning; }
    bool scanned() const { return m_scanned; }
    QVariantMap disk() const;
    QVariantList categories() const { return m_categories; }
    qint64 trashBytes() const { return m_trashBytes; }
    int trashCount() const { return m_trashCount; }
    QVariantList oldDownloads() const { return m_oldDownloads; }
    QVariantList duplicates() const { return m_duplicates; }
    QVariantList largeFiles() const { return m_largeFiles; }
    qint64 packagesBytes() const { return m_packagesBytes; }
    bool cleaning() const { return m_cleaning; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void emptyTrash();
    Q_INVOKABLE void trashFiles(const QStringList &paths);
    Q_INVOKABLE void cleanPackages();
    Q_INVOKABLE void reveal(const QString &path);
    Q_INVOKABLE static qint64 sizeOf(const QVariantList &items);
    Q_INVOKABLE static qint64 duplicateWaste(const QVariantList &groups);
    Q_INVOKABLE static QString formatSize(qint64 bytes);

Q_SIGNALS:
    void changed();
    void failed(const QString &message);

private:
    void runAfter(const QString &program, const QStringList &args);

    bool m_scanning = false, m_scanned = false, m_cleaning = false;
    QVariantList m_categories, m_oldDownloads, m_duplicates, m_largeFiles;
    qint64 m_trashBytes = 0, m_packagesBytes = 0;
    int m_trashCount = 0;
};
