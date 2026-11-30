#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Applications par défaut et « Ouvrir avec » (ADR 0059). Lit les applications installées et les
// fichiers mimeapps.list (utilisateur, session VinX, système) ; écrit dans ~/.config/mimeapps.list.
class DefaultApps : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    explicit DefaultApps(QObject *parent = nullptr);
    int revision() const { return m_revision; }

    // [{ id, label, current: { id, name, icon }, apps: [{ id, name, icon }] }]
    Q_INVOKABLE QVariantList categories() const;
    Q_INVOKABLE void setCategory(const QString &categoryId, const QString &desktopId);
    // Type MIME d'un fichier (par son contenu et son nom).
    Q_INVOKABLE QString mimeOf(const QString &path) const;
    Q_INVOKABLE QString mimeDescription(const QString &mime) const;
    // Applications capables d'ouvrir ce type : [{ id, name, icon, isDefault }], l'application par défaut en premier.
    Q_INVOKABLE QVariantList appsFor(const QString &mime) const;
    Q_INVOKABLE QVariantMap defaultFor(const QString &mime) const;
    Q_INVOKABLE void setDefault(const QString &mime, const QString &desktopId);
    Q_INVOKABLE bool openWith(const QString &desktopId, const QString &path) const;

Q_SIGNALS:
    void changed();

private:
    void writeDefaults(const QStringList &mimes, const QString &desktopId);
    int m_revision = 0;
};
