#include "brightness.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <algorithm>
#include <cmath>

static int readInt(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromLatin1(f.readAll()).trimmed().toInt() : -1;
}

Brightness::Brightness(QObject *parent)
    : QObject(parent)
{
    m_dir = qEnvironmentVariable("VINX_BACKLIGHT_DIR", QStringLiteral("/sys/class/backlight"));
    // Préfère le pilote de la carte graphique (intel_backlight, amdgpu_bl0…) aux interfaces ACPI génériques.
    const QStringList devs = QDir(m_dir).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString &d : devs) {
        if (readInt(m_dir + QLatin1Char('/') + d + QStringLiteral("/max_brightness")) <= 0)
            continue;
        if (m_device.isEmpty() || (m_device.startsWith(QLatin1String("acpi")) && !d.startsWith(QLatin1String("acpi"))))
            m_device = d;
    }
    // Les touches du clavier (PowerDevil) changent la valeur hors de VinX : relecture régulière légère.
    m_poll.setInterval(2000);
    connect(&m_poll, &QTimer::timeout, this, &Brightness::refresh);
    if (!m_device.isEmpty())
        m_poll.start();
    refresh();
}

void Brightness::refresh()
{
    if (m_device.isEmpty())
        return;
    const QString base = m_dir + QLatin1Char('/') + m_device;
    m_max = readInt(base + QStringLiteral("/max_brightness"));
    const int cur = readInt(base + QStringLiteral("/brightness"));
    if (m_max <= 0 || cur < 0)
        return;
    const double v = double(cur) / m_max;
    if (std::abs(v - m_value) > 0.001) {
        m_value = v;
        Q_EMIT changed();
    }
}

void Brightness::setValue(double v)
{
    if (m_device.isEmpty() || m_max <= 0)
        return;
    v = std::clamp(v, 0.02, 1.0);   // jamais un écran tout noir depuis le curseur
    const uint raw = uint(std::lround(v * m_max));
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.login1"),
                                                      QStringLiteral("/org/freedesktop/login1/session/auto"),
                                                      QStringLiteral("org.freedesktop.login1.Session"),
                                                      QStringLiteral("SetBrightness"));
    msg << QStringLiteral("backlight") << m_device << raw;
    QDBusConnection::systemBus().call(msg, QDBus::NoBlock);
    m_value = v;
    Q_EMIT changed();
}
