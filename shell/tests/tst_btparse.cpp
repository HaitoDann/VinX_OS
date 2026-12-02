#include <QtTest>

#include "btparse.h"

// Appareils Bluetooth lus dans BlueZ (ADR 0056).
class TestBtParse : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void devices()
    {
        BlueZObjects o;
        auto dev = [&o](const char *id, const QVariantMap &props) {
            o[QDBusObjectPath(QStringLiteral("/org/bluez/hci0/dev_") + QLatin1String(id))] = {{QStringLiteral("org.bluez.Device1"), props}};
        };
        o[QDBusObjectPath(QStringLiteral("/org/bluez/hci0"))] = {{QStringLiteral("org.bluez.Adapter1"), {{QStringLiteral("Powered"), true}}}};
        dev("AA", {{QStringLiteral("Alias"), QStringLiteral("Souris")}, {QStringLiteral("Address"), QStringLiteral("AA:AA")},
                   {QStringLiteral("Icon"), QStringLiteral("input-mouse")}, {QStringLiteral("Paired"), false}});
        dev("BB", {{QStringLiteral("Alias"), QStringLiteral("Casque")}, {QStringLiteral("Address"), QStringLiteral("BB:BB")},
                   {QStringLiteral("Icon"), QStringLiteral("audio-headset")}, {QStringLiteral("Paired"), true}, {QStringLiteral("Connected"), true}});
        // Sans nom (alias = adresse) et non associé : ignoré.
        dev("CC", {{QStringLiteral("Alias"), QStringLiteral("CC-CC")}, {QStringLiteral("Address"), QStringLiteral("CC:CC")}});
        const QVariantList d = btparse::devices(o);
        QCOMPARE(d.size(), 2);
        QCOMPARE(d[0].toMap().value(QStringLiteral("name")).toString(), QStringLiteral("Casque"));   // associés d'abord
        QVERIFY(d[0].toMap().value(QStringLiteral("connected")).toBool());
        QCOMPARE(d[1].toMap().value(QStringLiteral("name")).toString(), QStringLiteral("Souris"));
        QCOMPARE(btparse::kind(QStringLiteral("audio-headset")), QStringLiteral("audio"));
        QCOMPARE(btparse::kind(QStringLiteral("input-mouse")), QStringLiteral("input"));
        QCOMPARE(btparse::kind(QString()), QStringLiteral("other"));
    }
    // Agent d'association VinX (ADR 0062) : codes affichés et anciens codes PIN.
    void pairingCodes()
    {
        QCOMPARE(btparse::passkey(482915), QStringLiteral("482915"));
        QCOMPARE(btparse::passkey(42), QStringLiteral("000042"));          // toujours six chiffres
        const btparse::LegacyPin kb = btparse::legacyPin(QStringLiteral("input-keyboard"), 1234567);
        QVERIFY(kb.show);                                                 // clavier : code à taper
        QCOMPARE(kb.code, QStringLiteral("234567"));
        const btparse::LegacyPin audio = btparse::legacyPin(QStringLiteral("audio-headset"), 1234567);
        QVERIFY(!audio.show);
        QCOMPARE(audio.code, QStringLiteral("0000"));                     // casques, souris : code fixe
    }
};

QTEST_GUILESS_MAIN(TestBtParse)
#include "tst_btparse.moc"
