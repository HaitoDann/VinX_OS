#include "pointer.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusVariant>
#include <QDBusMessage>
#include <QTimer>

namespace {
const QString kService = QStringLiteral("org.kde.KWin");
const QString kManagerPath = QStringLiteral("/org/kde/KWin/InputDevice");
const QString kManager = QStringLiteral("org.kde.KWin.InputDeviceManager");
const QString kDevice = QStringLiteral("org.kde.KWin.InputDevice");

QStringList devices()
{
    QDBusInterface m(kService, kManagerPath, kManager);
    return m.isValid() ? m.property("devicesSysNames").toStringList() : QStringList();
}
} // namespace

Pointer::Pointer(QObject *parent) : QObject(parent)
{
    QDBusConnection::sessionBus().connect(kService, kManagerPath, kManager, QStringLiteral("deviceAdded"), this, SLOT(onDeviceAdded(QString)));
}

void Pointer::onDeviceAdded(const QString &)
{
    // Laisser KWin finir d'initialiser le périphérique.
    QTimer::singleShot(500, this, &Pointer::devicesChanged);
}

bool Pointer::hasTouchpad() const
{
    for (const QString &d : devices()) {
        QDBusInterface dev(kService, kManagerPath + QLatin1Char('/') + d, kDevice);
        if (dev.property("touchpad").toBool())
            return true;
    }
    return false;
}

void Pointer::apply(bool touchpadNatural, bool mouseNatural)
{
    for (const QString &d : devices()) {
        const QString path = kManagerPath + QLatin1Char('/') + d;
        QDBusInterface dev(kService, path, kDevice);
        if (!dev.isValid() || !dev.property("pointer").toBool() || !dev.property("supportsNaturalScroll").toBool())
            continue;
        const bool want = dev.property("touchpad").toBool() ? touchpadNatural : mouseNatural;
        if (dev.property("naturalScroll").toBool() == want)
            continue;
        QDBusMessage msg = QDBusMessage::createMethodCall(kService, path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"));
        msg << kDevice << QStringLiteral("naturalScroll") << QVariant::fromValue(QDBusVariant(want));
        QDBusConnection::sessionBus().asyncCall(msg);
    }
}
