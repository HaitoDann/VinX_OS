// Jeux (ADR 0073) : familles de manettes, noms des boutons, capteurs, identifiants Steam.
#include "gamingparse.h"

#include <QtTest>

class TestGaming : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void layouts()
    {
        QCOMPARE(gaming::layoutFor(0x054c), QStringLiteral("playstation"));
        QCOMPARE(gaming::layoutFor(0x057e), QStringLiteral("nintendo"));
        QCOMPARE(gaming::layoutFor(0x045e), QStringLiteral("xbox"));
        QCOMPARE(gaming::layoutFor(0x1234), QStringLiteral("generic"));
    }
    void labels()
    {
        QCOMPARE(gaming::buttonLabel(0x130, QStringLiteral("xbox")), QStringLiteral("A"));
        QCOMPARE(gaming::buttonLabel(0x130, QStringLiteral("playstation")), QStringLiteral("✕"));
        QCOMPARE(gaming::buttonLabel(0x130, QStringLiteral("nintendo")), QStringLiteral("B"));
        QCOMPARE(gaming::buttonLabel(0x133, QStringLiteral("playstation")), QStringLiteral("△"));
        QCOMPARE(gaming::buttonLabel(0x125, QStringLiteral("generic")), QStringLiteral("6"));
    }
    void sensors()
    {
        QCOMPARE(gaming::sensorKind(QStringLiteral("k10temp\n")), QStringLiteral("cpu"));
        QCOMPARE(gaming::sensorKind(QStringLiteral("amdgpu")), QStringLiteral("gpu"));
        QCOMPARE(gaming::sensorKind(QStringLiteral("nvme")), QString());
    }
    void steam()
    {
        QCOMPARE(gaming::steamAppId(QStringLiteral("steam steam://rungameid/570")), 570);
        QCOMPARE(gaming::steamAppId(QStringLiteral("firefox %u")), 0);
    }
};

QTEST_GUILESS_MAIN(TestGaming)
#include "tst_gaming.moc"
