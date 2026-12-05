#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QSocketNotifier>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Jeux (ADR 0073) : manettes reconnues par le noyau (batterie, test des boutons), températures,
// jaquettes Steam. Aucun pilote n'est installé ni remplacé : VinX lit ce que le noyau expose
// (/sys/class/input, /sys/class/power_supply, /sys/class/hwmon, /dev/input/js*).
class Gaming : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ name, path (/dev/input/jsN), vendor, product, layout, battery (-1 inconnu), charging, bus }]
    Q_PROPERTY(QVariantList gamepads READ gamepads NOTIFY gamepadsChanged)
    Q_PROPERTY(QString testing READ testing NOTIFY testingChanged)

public:
    explicit Gaming(QObject *parent = nullptr);
    QVariantList gamepads() const { return m_pads; }
    QString testing() const { return m_testPath; }

    Q_INVOKABLE void refresh();
    // Test des boutons : ouvre /dev/input/jsN et émet buttonChanged / axisChanged.
    // Les noms des boutons viennent de leurs codes evdev (même disposition pour tous les pilotes).
    Q_INVOKABLE QVariantList buttons(const QString &path) const;   // [{ index, label }]
    Q_INVOKABLE bool startTest(const QString &path);
    Q_INVOKABLE void stopTest();
    // { cpu: °C ou -1, gpu: °C ou -1 }
    Q_INVOKABLE QVariantMap temperatures() const;
    // Jaquette Steam (cache local de la bibliothèque) pour un lanceur, ou "".
    Q_INVOKABLE QString cover(const QString &exec) const;

Q_SIGNALS:
    void gamepadsChanged();
    void testingChanged();
    void buttonChanged(int index, bool pressed);
    void axisChanged(int index, int value);

private:
    void readEvents();
    QVariantList m_pads;
    QFileSystemWatcher m_watch;
    QTimer m_poll;
    int m_fd = -1;
    QSocketNotifier *m_notifier = nullptr;
    QString m_testPath;
};
