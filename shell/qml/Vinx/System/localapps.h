#pragma once

#include <QObject>
#include <functional>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Applications installées depuis un fichier téléchargé (ADR 0063) : paquet Debian (.deb), AppImage,
// référence Flatpak (.flatpakref). Utilisé par l'application « Installer » (vinx-installer) et par
// le Store (Installées → « Depuis un fichier »).
//  - .deb : PackageKit (pkcon install-local) ; mot de passe administrateur demandé par polkit.
//  - AppImage : rangée dans ~/Applications, rendue exécutable, ajoutée au lanceur (fichier .desktop
//    vinx-appimage-*.desktop) ; sans mot de passe, pour l'utilisateur seul.
//  - .flatpakref : flatpak install --user, comme le Store.
class LocalApps : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Fichier examiné : { kind, path, fileName, name, summary, description, version, publisher, homepage,
    //   size, iconUrl, package (deb), appId (flatpak), arch, compatible, installedVersion,
    //   action (install|update|reinstall|downgrade|added), extras [paquets ajoutés], depsProblem,
    //   alternative { source: "flathub", id, name } }
    Q_PROPERTY(QVariantMap info READ info NOTIFY infoChanged)
    Q_PROPERTY(bool inspecting READ inspecting NOTIFY infoChanged)
    // « » (prêt), « working », « done », « failed »
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(int progress READ progress NOTIFY stateChanged)
    Q_PROPERTY(QString message READ message NOTIFY stateChanged)
    // Application installée par la dernière opération (identifiant .desktop sans extension, « » si inconnu).
    Q_PROPERTY(QString installedDesktopId READ installedDesktopId NOTIFY stateChanged)
    // [{ kind, name, version, iconUrl, id }] : AppImage ajoutées et paquets installés depuis un fichier.
    Q_PROPERTY(QVariantList installed READ installed NOTIFY installedChanged)

public:
    explicit LocalApps(QObject *parent = nullptr);
    QVariantMap info() const { return m_info; }
    bool inspecting() const { return m_pendingSteps > 0; }
    QString state() const { return m_state; }
    int progress() const { return m_progress; }
    QString message() const { return m_message; }
    QString installedDesktopId() const { return m_desktopId; }
    QVariantList installed() const { return m_installed; }

    Q_INVOKABLE void inspect(const QString &path);
    Q_INVOKABLE void install();
    // AppImage : lancée une fois depuis son emplacement, sans l'ajouter.
    Q_INVOKABLE bool openOnce();
    // Ouvre l'application installée.
    Q_INVOKABLE bool launchInstalled();
    // Garde l'application installée dans le dock (org.vinx.Shell.pinApp).
    Q_INVOKABLE bool pinInstalled();
    Q_INVOKABLE void refreshInstalled();
    // Supprime une entrée de « installed » (id : chemin de l'AppImage, paquet Debian ou identifiant Flatpak).
    Q_INVOKABLE void remove(const QString &kind, const QString &id, const QString &label);

Q_SIGNALS:
    void infoChanged();
    void stateChanged();
    void installedChanged();

private:
    void inspectDeb(const QString &path);
    void inspectAppImage(const QString &path);
    void inspectFlatpakRef(const QString &path);
    void findAlternative(const QString &name);
    void stepDone();
    void setInfo(const QString &key, const QVariant &value);
    void setState(const QString &state, const QString &message = QString(), int progress = -1);
    void runTracked(const QString &program, const QStringList &args, const QString &okMessage, const QString &failMessage,
                    const std::function<void(bool)> &after = {});
    bool integrateAppImage();
    QString debDesktopId(const QString &package) const;
    QString cacheDir() const;
    QString saveIcon(const QByteArray &data, const QString &ext);

    QVariantMap m_info;
    int m_pendingSteps = 0;
    int m_serial = 0;
    QString m_state;
    int m_progress = -1;
    QString m_message;
    QString m_desktopId;
    QVariantList m_installed;
    QProcess *m_proc = nullptr;
};
