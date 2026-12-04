#include <QTemporaryDir>
#include <QtTest>

#include "media.h"
#include "storagescan.h"

// Stockage (doublons, gros fichiers, vieux téléchargements) et métadonnées du lecteur (ADR 0067).
class TestStorage : public QObject
{
    Q_OBJECT
    static void write(const QString &path, const QByteArray &data)
    {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QFile f(path);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(data);
    }

private Q_SLOTS:
    void scan()
    {
        QTemporaryDir d;
        const QByteArray big(4096, 'a'), other(4096, 'b');
        write(d.filePath("A/un.bin"), big);
        write(d.filePath("B/deux.bin"), big);       // doublon de un.bin
        write(d.filePath("B/trois.bin"), other);    // même taille, contenu différent
        write(d.filePath(".cache/cache.bin"), big); // dossier caché : ignoré
        write(d.filePath("petit.txt"), "x");
        const auto files = storagescan::listFiles(d.path(), 1000);
        QCOMPARE(files.size(), 3);
        const QVariantList dup = storagescan::duplicates(files);
        QCOMPARE(dup.size(), 1);
        QCOMPARE(dup.first().toMap().value("paths").toStringList().size(), 2);
        QCOMPARE(storagescan::duplicateWaste(dup), qint64(4096));
        QCOMPARE(storagescan::largeFiles(files, 4000).size(), 3);
        QCOMPARE(storagescan::largeFiles(files, 5000).size(), 0);
        QCOMPARE(storagescan::dirSize(d.path()), qint64(4 * 4096 + 1));

        QList<storagescan::FileItem> dl{{"/x/ancien.iso", 10, QDateTime::currentDateTime().addDays(-120)},
                                        {"/x/recent.pdf", 5, QDateTime::currentDateTime().addDays(-3)}};
        const QVariantList old = storagescan::olderThan(dl, 90);
        QCOMPARE(old.size(), 1);
        QCOMPARE(old.first().toMap().value("name").toString(), QString("ancien.iso"));
        QCOMPARE(storagescan::sizeOf(old), qint64(10));
    }

    void metadata()
    {
        const QVariantMap m = Media::parseMetadata({{"xesam:title", "Clair de lune"}, {"xesam:artist", QStringList{"Debussy", "Pollini"}},
                                                    {"mpris:length", qlonglong(302000000)}, {"mpris:artUrl", "file:///a.png"}});
        QCOMPARE(m.value("title").toString(), QString("Clair de lune"));
        QCOMPARE(m.value("artist").toString(), QString("Debussy, Pollini"));
        QCOMPARE(m.value("length").toDouble(), 302.0);
        // Sans titre : nom du fichier joué.
        QCOMPARE(Media::parseMetadata({{"xesam:url", "file:///home/a/Musique/chanson.mp3"}}).value("title").toString(), QString("chanson.mp3"));
    }
};

QTEST_GUILESS_MAIN(TestStorage)
#include "tst_storage.moc"
