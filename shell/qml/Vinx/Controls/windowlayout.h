#pragma once

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// Dispositions de fenêtres (ADR 0072) : demande au script KWin « vinxlayouts » de placer la
// fenêtre active (moitié, tiers, quart…). Sous Wayland, une application ne peut pas se placer
// elle-même : c'est KWin qui le fait. Sans KWin (aperçu, autre bureau), l'appel est sans effet.
class WindowLayout : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    Q_INVOKABLE void apply(const QString &id) const
    {
        QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/component/kwin"),
                                                        QStringLiteral("org.kde.kglobalaccel.Component"), QStringLiteral("invokeShortcut"));
        m << QStringLiteral("VinX Layout ") + id;
        QDBusConnection::sessionBus().asyncCall(m);
    }
};
