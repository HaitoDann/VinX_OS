#pragma once

#include "icsparse.h"

#include <QHash>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;

// Agenda (ADR 0060) : rendez-vous locaux (~/.local/share/vinx/agenda.ics) et agendas abonnés en
// lecture seule par leur adresse iCal (Google, Nextcloud, Outlook…), relus toutes les 30 minutes.
// Événement : { uid, title, location, start, end, allDay, color, source, local }.
class Agenda : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(QVariantList sources READ sources NOTIFY changed)   // [{ name, url, color, error }]

public:
    explicit Agenda(QObject *parent = nullptr);
    int revision() const { return m_revision; }
    QVariantList sources() const;

    Q_INVOKABLE QVariantList eventsOn(const QDate &day) const;
    Q_INVOKABLE QVariantList upcoming(int days = 7, int max = 5) const;
    // Jours du mois qui ont au moins un rendez-vous (numéros 1…31).
    Q_INVOKABLE QVariantList markedDays(int year, int month) const;
    // Heures « HH:mm » ; vides : journée entière.
    Q_INVOKABLE bool addEvent(const QString &title, const QDate &day, const QString &startTime,
                              const QString &endTime, const QString &location = {});
    Q_INVOKABLE void removeEvent(const QString &uid);
    Q_INVOKABLE bool addSource(const QString &name, const QString &url);
    Q_INVOKABLE void removeSource(const QString &url);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private:
    struct Source { QString name, url, color, error; QList<ics::Event> events; };
    QList<Source> m_sources;
    QList<ics::Event> m_local;
    QNetworkAccessManager *m_net = nullptr;
    QTimer m_timer;
    int m_revision = 0;

    QVariantList collect(const QDateTime &from, const QDateTime &to) const;
    void loadSources();
    void saveSources() const;
    void saveLocal() const;
    void fetch(int index);
    void bump() { ++m_revision; Q_EMIT changed(); }
    static QString localFile();
    static QString cacheFile(const QString &url);
};
