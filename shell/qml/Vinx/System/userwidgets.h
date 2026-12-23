#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Widgets personnels du bureau (ADR 0085) : fichiers ~/.local/share/vinx/widgets/<nom>.qml, posés par
// VinX Studio. Cette classe ne fait que lire et écrire les fichiers ; ce qui peut être chargé est
// décidé par StudioComponents.js (refusal, desktop).
class UserWidgets : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ name, title, path, text }], par nom.
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit UserWidgets(QObject *parent = nullptr);

    QVariantList items() const { return m_items; }
    // Nom de fichier tiré d'un identifiant : « Ma météo » → « ma-meteo » ; "" si rien d'utilisable.
    Q_INVOKABLE static QString nameFor(const QString &identifier);
    Q_INVOKABLE bool exists(const QString &name) const;
    Q_INVOKABLE bool install(const QString &name, const QString &text);
    // Met à la corbeille.
    Q_INVOKABLE bool remove(const QString &name);

    // À appeler juste avant de charger des widgets. Faux si le bureau s'est arrêté deux fois de suite
    // dans les secondes suivant un chargement (repère effacé après 10 s sans arrêt).
    Q_INVOKABLE bool guard();

Q_SIGNALS:
    void itemsChanged();

private:
    void reload();
    QString file(const QString &name) const;

    QString m_dir;
    QString m_marker;
    QVariantList m_items;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
    QTimer m_healthy;
};
