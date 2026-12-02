#pragma once

#include <QDBusObjectPath>
#include <QMap>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <algorithm>

// Appareils Bluetooth (ADR 0056) : lecture de GetManagedObjects de BlueZ (org.bluez, « / »).
using BlueZObjects = QMap<QDBusObjectPath, QMap<QString, QVariantMap>>;

namespace btparse {

// [{ path, name, address, icon, paired, connected, trusted }] des appareils de l'adaptateur ;
// appareils associés d'abord, puis par nom. Les appareils sans nom (adresse seule) sont ignorés
// pendant une recherche, sauf s'ils sont associés.
inline QVariantList devices(const BlueZObjects &objects, const QString &adapterPath = QStringLiteral("/org/bluez/hci0"))
{
    QVariantList out;
    for (auto it = objects.cbegin(); it != objects.cend(); ++it) {
        const QVariantMap d = it.value().value(QStringLiteral("org.bluez.Device1"));
        if (d.isEmpty() || !it.key().path().startsWith(adapterPath + QLatin1Char('/')))
            continue;
        const bool paired = d.value(QStringLiteral("Paired")).toBool();
        QString name = d.value(QStringLiteral("Alias")).toString();
        if (name.isEmpty())
            name = d.value(QStringLiteral("Name")).toString();
        const QString address = d.value(QStringLiteral("Address")).toString();
        // BlueZ met l'adresse (avec des « - ») comme alias quand l'appareil n'a pas de nom.
        const bool anonymous = name.isEmpty() || QString(name).replace(QLatin1Char('-'), QLatin1Char(':')) == address;
        if (anonymous && !paired)
            continue;
        out.append(QVariantMap{{QStringLiteral("path"), it.key().path()}, {QStringLiteral("name"), anonymous ? address : name},
                               {QStringLiteral("address"), address}, {QStringLiteral("icon"), d.value(QStringLiteral("Icon")).toString()},
                               {QStringLiteral("paired"), paired}, {QStringLiteral("connected"), d.value(QStringLiteral("Connected")).toBool()},
                               {QStringLiteral("trusted"), d.value(QStringLiteral("Trusted")).toBool()}});
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        const QVariantMap x = a.toMap(), y = b.toMap();
        if (x.value(QStringLiteral("paired")).toBool() != y.value(QStringLiteral("paired")).toBool())
            return x.value(QStringLiteral("paired")).toBool();
        return x.value(QStringLiteral("name")).toString().localeAwareCompare(y.value(QStringLiteral("name")).toString()) < 0;
    });
    return out;
}

// Icône BlueZ (« audio-headset », « input-mouse »…) → pictogramme VinX et libellé du type.
inline QString kind(const QString &icon)
{
    if (icon.startsWith(QLatin1String("audio"))) return QStringLiteral("audio");
    if (icon.startsWith(QLatin1String("input"))) return QStringLiteral("input");
    if (icon.startsWith(QLatin1String("phone"))) return QStringLiteral("phone");
    if (icon.startsWith(QLatin1String("computer"))) return QStringLiteral("computer");
    return QStringLiteral("other");
}

// Code à six chiffres de l'association (passkey BlueZ, 0 à 999999), toujours sur six chiffres.
inline QString passkey(uint value)
{
    return QStringLiteral("%1").arg(value % 1000000, 6, 10, QLatin1Char('0'));
}

// Ancienne association (code PIN, appareils d'avant Bluetooth 2.1) demandée par BlueZ :
// - clavier : code aléatoire à six chiffres, affiché, à taper sur le clavier puis Entrée ;
// - autres (casques, souris, voitures) : « 0000 », le code fixe de la quasi-totalité de ces appareils.
// random : nombre aléatoire fourni par l'appelant (testable).
struct LegacyPin {
    QString code;
    bool show = false;
};
inline LegacyPin legacyPin(const QString &icon, quint32 random)
{
    if (icon == QLatin1String("input-keyboard"))
        return {passkey(random % 1000000), true};
    return {QStringLiteral("0000"), false};
}

} // namespace btparse
