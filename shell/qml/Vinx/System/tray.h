#pragma once

#include <QDBusContext>
#include <QHash>
#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QVariantList>
#include <QJSEngine>
#include <QQmlEngine>
#include <QtQml/qqmlregistration.h>

class TrayWatcher;

// Zone de notification (ADR 0057) : hôte StatusNotifierItem. Lit les icônes des applications
// (KDE Connect, Nextcloud, Discord…) auprès du service org.kde.StatusNotifierWatcher (kded), relaie
// clics et menus (com.canonical.dbusmenu). Actif seulement dans le processus vinx-shell.
class Tray : public QObject, protected QDBusContext
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ key, id, title, tooltip, iconName, iconSource, status, hasMenu, itemIsMenu }], éléments passifs exclus.
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit Tray(QObject *parent = nullptr);
    static Tray *instance();
    // Même objet pour QML et pour le fournisseur d'images.
    // Enregistre aussi le fournisseur d'images « tray » dans le moteur QML qui l'utilise.
    static Tray *create(QQmlEngine *engine, QJSEngine *);
    QVariantList items() const;
    QImage pixmap(const QString &key) const { return m_pixmaps.value(key); }

    Q_INVOKABLE void activate(const QString &key, int x, int y);
    Q_INVOKABLE void secondaryActivate(const QString &key, int x, int y);
    // Menu de l'élément : [{ id, text, enabled, checked, checkable, separator }] (premier niveau).
    Q_INVOKABLE QVariantList menu(const QString &key);
    Q_INVOKABLE void triggerMenu(const QString &key, int id);

Q_SIGNALS:
    void itemsChanged();

private Q_SLOTS:
    void itemRegistered(const QString &item);
    void itemUnregistered(const QString &item);
    void itemChanged();
    void watcherAppeared();
    void load(const QString &item);

private:
    void registerHost();
    QHash<QString, QVariantMap> m_items;   // clé « service/chemin »
    QHash<QString, QImage> m_pixmaps;
    QStringList m_order;
    QString m_hostName;
    TrayWatcher *m_watcher = nullptr;   // recensement tenu par VinX (ADR 0058), sinon kded
    int m_revision = 0;
};

// image://tray/<clé>?<révision> : icône fournie en pixels par l'application.
class TrayImageProvider : public QQuickImageProvider
{
public:
    TrayImageProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString &id, QSize *size, const QSize &requested) override;
};

inline Tray *Tray::create(QQmlEngine *engine, QJSEngine *)
{
    Tray *t = instance();
    QJSEngine::setObjectOwnership(t, QJSEngine::CppOwnership);
    if (engine && !engine->imageProvider(QStringLiteral("tray")))
        engine->addImageProvider(QStringLiteral("tray"), new TrayImageProvider);
    return t;
}
