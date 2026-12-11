#pragma once

#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Luminosité de l'écran intégré (ADR 0076) : lue dans /sys/class/backlight, écrite par logind
// (Session.SetBrightness, sans droits administrateur). available = false sans rétroéclairage.
// VINX_BACKLIGHT_DIR remplace /sys/class/backlight (tests).
class Brightness : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(double value READ value WRITE setValue NOTIFY changed)   // 0..1

public:
    explicit Brightness(QObject *parent = nullptr);
    bool available() const { return !m_device.isEmpty(); }
    double value() const { return m_value; }
    void setValue(double v);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private:
    QString m_dir, m_device;
    int m_max = 0;
    double m_value = 0;
    QTimer m_poll;
};
