#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

// Sens du défilement (ADR 0068) : « défilement naturel » des pavés tactiles et des souris, réglé
// sur chaque périphérique par le D-Bus de KWin (org.kde.KWin.InputDevice.naturalScroll), qui
// l'enregistre aussi dans kcminputrc. Réappliqué au démarrage du shell et à chaque branchement.
class Pointer : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit Pointer(QObject *parent = nullptr);
    Q_INVOKABLE void apply(bool touchpadNatural, bool mouseNatural);
    Q_INVOKABLE bool hasTouchpad() const;

Q_SIGNALS:
    void devicesChanged();

private Q_SLOTS:
    void onDeviceAdded(const QString &sysName);
};
