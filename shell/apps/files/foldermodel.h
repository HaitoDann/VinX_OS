#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include "folderentry.h"

#ifdef VINX_HAVE_KIO
class KCoreDirLister;
#endif

// Contenu d'un dossier pour le QML. Moteur KIO (dossiers locaux, corbeille, réseau,
// périphériques) si disponible à la compilation, sinon lecture locale (QDir).
class FolderModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QUrl url READ url WRITE setUrl NOTIFY urlChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY showHiddenChanged)
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString title READ title NOTIFY urlChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY urlChanged)
    // Tri : « name », « modified », « size » ou « type » ; dossiers toujours en premier.
    Q_PROPERTY(QString sortKey READ sortKey WRITE setSortKey NOTIFY sortChanged)
    Q_PROPERTY(bool sortDescending READ sortDescending WRITE setSortDescending NOTIFY sortChanged)
    // Éléments cachés (nom commençant par un point) du dossier, affichés ou non.
    Q_PROPERTY(int hiddenCount READ hiddenCount NOTIFY countChanged)
    // Recherche dans les sous-dossiers (0.65) : avec un filtre, résultats de toute l'arborescence locale.
    Q_PROPERTY(bool recursive READ recursive WRITE setRecursive NOTIFY recursiveChanged)
    Q_PROPERTY(bool searching READ searching NOTIFY searchingChanged)

public:
    enum Roles { NameRole = Qt::UserRole + 1, UrlRole, PathRole, IsDirRole, SizeRole, SizeTextRole,
                 ModifiedRole, MimeTypeRole, IconNameRole, IsImageRole, LocationRole, DisplayNameRole };

    explicit FolderModel(QObject *parent = nullptr);
    ~FolderModel() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QUrl url() const { return m_url; }
    void setUrl(const QUrl &url);
    bool showHidden() const { return m_showHidden; }
    void setShowHidden(bool v);
    QString filter() const { return m_filter; }
    void setFilter(const QString &f);
    int count() const { return int(m_visible.size()); }
    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    QString title() const;
    bool canGoUp() const;
    QString sortKey() const { return m_sortKey; }
    void setSortKey(const QString &k);
    bool sortDescending() const { return m_sortDescending; }
    void setSortDescending(bool d);
    int hiddenCount() const { return m_hiddenCount; }
    bool recursive() const { return m_recursive; }
    void setRecursive(bool r);
    bool searching() const { return m_searching; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE QUrl parentUrl() const;
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfName(const QString &name) const;
    // Fil d'Ariane : [{ name, url }] du dossier racine au dossier courant.
    Q_INVOKABLE QVariantList breadcrumb() const;
    // Emplacements de la barre latérale : [{ name, url, icon, section }].
    Q_INVOKABLE static QVariantList places();
    // Convertit un texte saisi (« ~/Documents », « /tmp », « smb://… ») en URL.
    Q_INVOKABLE static QUrl urlFromText(const QString &text);
    Q_INVOKABLE static QString formatSize(qint64 bytes);
    // Espace libre du disque du dossier personnel : « 42 Go libres sur 237 Go ».
    Q_INVOKABLE static QString homeDiskSummary();
    // Part occupée du disque personnel (0 à 1), -1 si inconnue.
    Q_INVOKABLE static double homeDiskUsage();
    Q_INVOKABLE static bool kioAvailable();
    // Arborescence : sous-dossiers locaux de url, triés : [{ name, url, hasChildren }].
    Q_INVOKABLE static QVariantList subfolders(const QUrl &url, bool showHidden = false);

Q_SIGNALS:
    void urlChanged();
    void showHiddenChanged();
    void filterChanged();
    void countChanged();
    void sortChanged();
    void recursiveChanged();
    void searchingChanged();
    // Liste mise à jour (lecture terminée, fichier ajouté ou renommé), même à nombre égal.
    void entriesUpdated();
    void loadingChanged();
    void errorChanged();

private:
    void setEntries(QList<FolderEntry> entries);
    void applyFilter();
    void setLoading(bool v);
    void setError(const QString &e);
    void listLocal();
    void sortEntries(QList<FolderEntry> &entries) const;
    bool recursiveActive() const;
    void startSearch();

    QUrl m_url;
    bool m_showHidden = false;
    QString m_filter;
    bool m_loading = false;
    QString m_error;
    QList<FolderEntry> m_all;
    QList<FolderEntry> m_visible;
    QString m_sortKey = QStringLiteral("name");
    bool m_sortDescending = false;
    int m_hiddenCount = 0;
    bool m_recursive = false;
    bool m_searching = false;
    quint64 m_searchGeneration = 0;
    QTimer *m_searchDelay = nullptr;
    quint64 m_generation = 0;           // lecture en cours (les lectures périmées sont ignorées)
    QFileSystemWatcher m_watcher;
#ifdef VINX_HAVE_KIO
    KCoreDirLister *m_lister = nullptr;
#endif
};
