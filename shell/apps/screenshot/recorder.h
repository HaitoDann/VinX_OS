#pragma once

#include <QDateTime>
#include <QObject>
#include <QProcess>
#include <QRect>
#include <QVariantMap>

// Enregistrement de l'écran (ADR 0060) : portail ScreenCast (choix de l'écran ou de la fenêtre
// par le système), flux PipeWire enregistré par GStreamer dans Vidéos. Pendant l'enregistrement,
// le service D-Bus org.vinx.Recorder (Stop, StartedAt) permet à la barre d'afficher la durée.
class Recorder : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.vinx.Recorder")
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)

public:
    explicit Recorder(QObject *parent = nullptr);
    bool active() const { return m_process != nullptr; }

    // source : "screen" (écran entier), "window" ou "zone" ; zone en pixels logiques de l'écran « screenName ».
    Q_INVOKABLE void start(const QString &source, const QString &screenName, const QRect &zone, bool microphone, bool desktopAudio);

public Q_SLOTS:
    Q_SCRIPTABLE void Stop();
    Q_SCRIPTABLE qlonglong StartedAt() const { return m_started.toMSecsSinceEpoch(); }

Q_SIGNALS:
    void activeChanged();
    void failed(const QString &message);
    void finished(const QString &file);

private Q_SLOTS:
    void onResponse(uint code, const QVariantMap &results);

private:
    enum Step { Idle, Creating, Selecting, Starting };
    Step m_step = Idle;
    QString m_session, m_source, m_screen, m_output;
    QRect m_zone;
    bool m_mic = false, m_desktop = false;
    QProcess *m_process = nullptr;
    QDateTime m_started;
    int m_token = 0;

    QString request(const QString &method, const QList<QVariant> &args, QVariantMap options);
    void launch(uint node, const QSize &streamSize, int fd);
    void fail(const QString &message);
    void notifyDone();
};
