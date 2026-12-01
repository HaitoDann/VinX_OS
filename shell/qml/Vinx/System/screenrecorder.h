#pragma once

#include <QDBusServiceWatcher>
#include <QDateTime>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// Enregistrement de l'écran en cours (ADR 0060), vu par la barre : service D-Bus org.vinx.Recorder
// publié par vinx-screenshot pendant qu'il filme.
class ScreenRecorder : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool active READ active NOTIFY changed)
    Q_PROPERTY(QDateTime startedAt READ startedAt NOTIFY changed)

public:
    explicit ScreenRecorder(QObject *parent = nullptr);
    bool active() const { return m_active; }
    QDateTime startedAt() const { return m_started; }
    Q_INVOKABLE void stop() const;
    // Aperçu et tests : simule un enregistrement en cours.
    Q_INVOKABLE void preview(bool on);

Q_SIGNALS:
    void changed();

private:
    void refresh();
    QDBusServiceWatcher m_watcher;
    bool m_active = false;
    QDateTime m_started;
};
