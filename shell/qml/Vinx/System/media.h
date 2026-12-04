#pragma once

#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Lecteur de musique du centre de contrôle (ADR 0067) : lecteurs MPRIS sur le bus de session
// (Spotify, VLC, Firefox avec YouTube…). Le lecteur qui joue est choisi, sinon le dernier actif.
// Démo : VINX_MEDIA_DEMO=1 simule un morceau en cours (captures, tests).
class Media : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(bool playing READ playing NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString artist READ artist NOTIFY changed)
    Q_PROPERTY(QString player READ player NOTIFY changed)
    Q_PROPERTY(QUrl artUrl READ artUrl NOTIFY changed)
    Q_PROPERTY(bool canGoNext READ canGoNext NOTIFY changed)
    Q_PROPERTY(bool canGoPrevious READ canGoPrevious NOTIFY changed)
    // Position et durée en secondes (durée 0 : inconnue, flux en direct).
    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double length READ length NOTIFY changed)

public:
    explicit Media(QObject *parent = nullptr);
    bool available() const { return !m_service.isEmpty(); }
    bool playing() const { return m_status == QLatin1String("Playing"); }
    QString title() const { return m_title; }
    QString artist() const { return m_artist; }
    QString player() const { return m_player; }
    QUrl artUrl() const { return m_art; }
    bool canGoNext() const { return m_canNext; }
    bool canGoPrevious() const { return m_canPrev; }
    double position() const;
    double length() const { return m_length; }

    Q_INVOKABLE void playPause();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void seek(double seconds);
    Q_INVOKABLE void raise();   // affiche la fenêtre du lecteur

    // Métadonnées MPRIS → { title, artist, art, length } (testé).
    static QVariantMap parseMetadata(const QVariantMap &meta);

Q_SIGNALS:
    void changed();
    void positionChanged();

private Q_SLOTS:
    void scan();
    void onPropertiesChanged(const QString &iface, const QVariantMap &changed, const QStringList &invalidated);
    void onNameOwnerChanged(const QString &name, const QString &oldOwner, const QString &newOwner);

private:
    void readPlayer(const QString &service);
    void call(const QString &method, const QVariantList &args = {});

    bool m_demo = false;
    QString m_service;
    QStringList m_services;
    QString m_status, m_title, m_artist, m_player, m_trackId;
    QUrl m_art;
    bool m_canNext = false, m_canPrev = false;
    double m_length = 0;
    double m_pos = 0;                // position lue (s)
    qint64 m_posStamp = 0;           // instant de la lecture (ms)
    QTimer m_tick;
};
