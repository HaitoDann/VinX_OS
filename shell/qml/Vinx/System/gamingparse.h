#pragma once

#include <QRegularExpression>
#include <QString>
#include <QStringList>

// Jeux (ADR 0073) : fonctions pures, testées (tests/tst_gaming.cpp).
namespace gaming {

// Famille de manette d'après l'identifiant USB du fabricant : décide seulement des NOMS affichés
// des boutons (A/B/X/Y, croix/rond/carré/triangle…). Le pilote, lui, est celui du noyau.
inline QString layoutFor(quint16 vendor)
{
    switch (vendor) {
    case 0x054c: return QStringLiteral("playstation");   // Sony (hid-playstation, hid-sony)
    case 0x057e: return QStringLiteral("nintendo");      // Nintendo (hid-nintendo)
    case 0x045e: case 0x0e6f: case 0x24c6: case 0x0f0d: case 0x1532: case 0x2dc8: case 0x046d:
        return QStringLiteral("xbox");                   // Microsoft et compatibles XInput (xpad)
    default: return QStringLiteral("generic");
    }
}

// Nom d'un bouton d'après son code evdev (linux/input-event-codes.h), qui ne dépend pas du modèle :
// le noyau range tous les pilotes de manette sur la même disposition (BTN_SOUTH = bouton du bas…).
inline QString buttonLabel(int code, const QString &layout)
{
    const bool ps = layout == QLatin1String("playstation"), nin = layout == QLatin1String("nintendo");
    switch (code) {
    case 0x130: return ps ? QStringLiteral("✕") : nin ? QStringLiteral("B") : QStringLiteral("A");   // BTN_SOUTH
    case 0x131: return ps ? QStringLiteral("○") : nin ? QStringLiteral("A") : QStringLiteral("B");   // BTN_EAST
    case 0x133: return ps ? QStringLiteral("△") : nin ? QStringLiteral("X") : QStringLiteral("Y");   // BTN_NORTH
    case 0x134: return ps ? QStringLiteral("□") : nin ? QStringLiteral("Y") : QStringLiteral("X");   // BTN_WEST
    case 0x136: return ps ? QStringLiteral("L1") : QStringLiteral("LB");
    case 0x137: return ps ? QStringLiteral("R1") : QStringLiteral("RB");
    case 0x138: return ps ? QStringLiteral("L2") : QStringLiteral("LT");
    case 0x139: return ps ? QStringLiteral("R2") : QStringLiteral("RT");
    case 0x13a: return ps ? QStringLiteral("Share") : nin ? QStringLiteral("−") : QStringLiteral("View");
    case 0x13b: return ps ? QStringLiteral("Options") : nin ? QStringLiteral("+") : QStringLiteral("Menu");
    case 0x13c: return ps ? QStringLiteral("PS") : nin ? QStringLiteral("Home") : QStringLiteral("Guide");
    case 0x13d: return ps ? QStringLiteral("L3") : QStringLiteral("LS");
    case 0x13e: return ps ? QStringLiteral("R3") : QStringLiteral("RS");
    case 0x220: return QStringLiteral("↑");
    case 0x221: return QStringLiteral("↓");
    case 0x222: return QStringLiteral("←");
    case 0x223: return QStringLiteral("→");
    default: return QStringLiteral("%1").arg(code - 0x120 + 1);   // manette générique : numéro du bouton
    }
}

// Capteur hwmon : « cpu », « gpu » ou "" selon son nom (/sys/class/hwmon/hwmonN/name).
inline QString sensorKind(const QString &name)
{
    static const QStringList cpu{QStringLiteral("k10temp"), QStringLiteral("coretemp"), QStringLiteral("zenpower"), QStringLiteral("cpu_thermal")};
    static const QStringList gpu{QStringLiteral("amdgpu"), QStringLiteral("radeon"), QStringLiteral("nouveau"), QStringLiteral("i915"), QStringLiteral("xe")};
    const QString n = name.trimmed();
    if (cpu.contains(n)) return QStringLiteral("cpu");
    if (gpu.contains(n)) return QStringLiteral("gpu");
    return {};
}

// Identifiant Steam d'un lanceur (.desktop créé par Steam : « steam steam://rungameid/1234 »), 0 sinon.
inline int steamAppId(const QString &exec)
{
    static const QRegularExpression re(QStringLiteral("steam://rungameid/(\\d+)"));
    const auto m = re.match(exec);
    return m.hasMatch() ? m.captured(1).toInt() : 0;
}

} // namespace gaming
