#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "fileops.h"
#include "foldermodel.h"
#include "fileops_tools.h"
#include <QImage>
#include <QImageReader>

// Moteur local de Fichiers (le moteur KIO est vérifié par la CI Debian à la compilation).
class TestFiles : public QObject
{
    Q_OBJECT
    QTemporaryDir m_dir;

    QString path(const QString &rel) const { return m_dir.filePath(rel); }
    void touch(const QString &rel) { QFile f(path(rel)); QVERIFY(f.open(QIODevice::WriteOnly)); f.write("x"); }
    static QStringList names(const FolderModel &m)
    {
        QStringList out;
        for (int i = 0; i < m.count(); ++i)
            out << m.get(i).value("name").toString();
        return out;
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(m_dir.isValid());
        QDir(m_dir.path()).mkdir("dossier");
        touch("fichier10.txt");
        touch("fichier2.txt");
        touch(".cache");
    }

    void sortAndHidden()
    {
        FolderModel m;
        m.setUrl(QUrl::fromLocalFile(m_dir.path()));
        // Lecture en arrière-plan (0.64) : la liste arrive un peu après.
        QTRY_COMPARE(names(m), QStringList({"dossier", "fichier2.txt", "fichier10.txt"}));
        QCOMPARE(m.hiddenCount(), 1);
        m.setShowHidden(true);
        QCOMPARE(m.count(), 4);
        m.setFilter("FICHIER1");
        QCOMPARE(names(m), QStringList({"fichier10.txt"}));
        m.setFilter({});
        m.setShowHidden(false);
        // Tri décroissant : dossiers toujours d'abord.
        m.setSortDescending(true);
        QCOMPARE(names(m), QStringList({"dossier", "fichier10.txt", "fichier2.txt"}));
        m.setSortDescending(false);
        // Fichier ajouté : une ligne insérée, sans réinitialiser le modèle.
        QSignalSpy resets(&m, &QAbstractItemModel::modelReset);
        QSignalSpy inserts(&m, &QAbstractItemModel::rowsInserted);
        QFile f(path("fichier3.txt"));
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.close();
        m.refresh();
        QTRY_COMPARE(names(m), QStringList({"dossier", "fichier2.txt", "fichier3.txt", "fichier10.txt"}));
        QCOMPARE(resets.count(), 0);
        QCOMPARE(inserts.count(), 1);
        QFile::remove(path("fichier3.txt"));
    }

    void recursiveSearch()
    {
        FolderModel m;
        m.setUrl(QUrl::fromLocalFile(m_dir.path()));
        QTRY_VERIFY(m.count() > 0);
        QFile f(path("dossier/fichier-profond.txt"));
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.close();
        m.setRecursive(true);
        m.setFilter("profond");
        QTRY_COMPARE(m.count(), 1);
        QCOMPARE(m.get(0).value("name").toString(), QStringLiteral("dossier/fichier-profond.txt"));
        QCOMPARE(m.get(0).value("displayName").toString(), QStringLiteral("fichier-profond.txt"));
        QCOMPARE(m.get(0).value("location").toString(), QStringLiteral("dossier"));
        m.setRecursive(false);
        QTRY_COMPARE(m.count(), 0);                       // dans ce dossier seul : rien
        m.setFilter({});
        QFile::remove(path("dossier/fichier-profond.txt"));
    }

    void subfolders()
    {
        const QVariantList l = FolderModel::subfolders(QUrl::fromLocalFile(m_dir.path()));
        QCOMPARE(l.size(), 1);
        QCOMPARE(l.first().toMap().value("name").toString(), QStringLiteral("dossier"));
    }

    void uniqueNames()
    {
        const QStringList taken{"a.txt", "a (2).txt", "Dossier"};
        auto exists = [&taken](const QString &n) { return taken.contains(n); };
        QCOMPARE(uniqueName("b.txt", exists), QStringLiteral("b.txt"));
        QCOMPARE(uniqueName("a.txt", exists), QStringLiteral("a (3).txt"));
        QCOMPARE(uniqueName("Dossier", exists), QStringLiteral("Dossier (2)"));
    }

    void breadcrumbAndParent()
    {
        FolderModel m;
        m.setUrl(QUrl::fromLocalFile(path("dossier")));
        QCOMPARE(m.parentUrl(), QUrl::fromLocalFile(m_dir.path()));
        QCOMPARE(m.breadcrumb().last().toMap().value("name").toString(), QStringLiteral("dossier"));
        QCOMPARE(FolderModel::urlFromText("/tmp/"), QUrl::fromLocalFile("/tmp"));
    }

    void operations()
    {
        FileOps ops;
        QSignalSpy done(&ops, &FileOps::done);
        const QUrl dest = QUrl::fromLocalFile(path("dossier"));

        ops.copy({QUrl::fromLocalFile(path("fichier2.txt"))}, dest);
        QVERIFY(done.wait());
        QVERIFY(QFile::exists(path("dossier/fichier2.txt")));
        ops.copy({QUrl::fromLocalFile(path("fichier2.txt"))}, dest);   // conflit → « (2) »
        QVERIFY(done.wait());
        QVERIFY(QFile::exists(path("dossier/fichier2 (2).txt")));

        ops.move({QUrl::fromLocalFile(path("fichier10.txt"))}, dest);
        QVERIFY(done.wait());
        QVERIFY(!QFile::exists(path("fichier10.txt")));
        QVERIFY(QFile::exists(path("dossier/fichier10.txt")));

        ops.rename(QUrl::fromLocalFile(path("dossier/fichier10.txt")), "renommé.txt");
        QVERIFY(QFile::exists(path("dossier/renommé.txt")));

        const QString created = ops.createFolder(dest, "Nouveau dossier");
        QCOMPARE(created, QStringLiteral("Nouveau dossier"));
        QCOMPARE(ops.createFolder(dest, "Nouveau dossier"), QStringLiteral("Nouveau dossier (2)"));

        ops.copy({dest}, dest);   // dossier dans lui-même : refusé
        QSignalSpy failed(&ops, &FileOps::failed);
        QVERIFY(failed.wait() || failed.count() == 1);

        ops.deletePermanently({QUrl::fromLocalFile(path("dossier/renommé.txt"))});
        QVERIFY(!QFile::exists(path("dossier/renommé.txt")));
    }

    void conflictModes()
    {
        QTemporaryDir src, dst;
        auto write = [](const QString &path, const QByteArray &data) { QFile f(path); f.open(QIODevice::WriteOnly); f.write(data); };
        write(src.filePath("a.txt"), "nouveau");
        write(src.filePath("b.txt"), "b");
        write(dst.filePath("a.txt"), "ancien");
        FileOps ops;
        QSignalSpy done(&ops, &FileOps::done);
        const QList<QUrl> urls{QUrl::fromLocalFile(src.filePath("a.txt")), QUrl::fromLocalFile(src.filePath("b.txt"))};
        const QUrl dest = QUrl::fromLocalFile(dst.path());
        QCOMPARE(ops.conflicts(urls, dest), QStringList({"a.txt"}));

        ops.copy(urls, dest, FileOps::Skip);
        QVERIFY(done.wait());
        QFile a(dst.filePath("a.txt")); a.open(QIODevice::ReadOnly);
        QCOMPARE(a.readAll(), QByteArray("ancien"));
        a.close();
        QVERIFY(QFile::exists(dst.filePath("b.txt")));

        ops.copy({urls[0]}, dest, FileOps::Replace);
        QVERIFY(done.wait());
        a.open(QIODevice::ReadOnly);
        QCOMPARE(a.readAll(), QByteArray("nouveau"));
        a.close();

        ops.copy({urls[0]}, dest, FileOps::KeepBoth);
        QVERIFY(done.wait());
        QVERIFY(QFile::exists(dst.filePath("a (2).txt")));
    }

    void sizes()
    {
        QVERIFY(FolderModel::formatSize(512).contains("512"));
        QCOMPARE(FolderModel::formatSize(1536), QLocale().toString(1.5, 'f', 1) + " Ko");
    }

    // Outils du quotidien (ADR 0067).
    void batchNames()
    {
        const QStringList in{"IMG_1.jpg", "IMG_2.JPG", "notes"};
        filetools::RenameSpec s;
        s.a = "Vacances";
        QCOMPARE(filetools::batchNames(in, s), (QStringList{"Vacances 001.jpg", "Vacances 002.JPG", "Vacances 003"}));
        s.digits = 0;
        QCOMPARE(filetools::batchNames(in, s).first(), QString("Vacances 1.jpg"));
        s = {}; s.mode = "replace"; s.a = "img_"; s.b = "Photo ";
        QCOMPARE(filetools::batchNames(in, s), (QStringList{"Photo 1.jpg", "Photo 2.JPG", "notes"}));
        s = {}; s.mode = "add"; s.a = "2026 - ";
        QCOMPARE(filetools::batchNames({"a.txt"}, s).first(), QString("2026 - a.txt"));
        // Doublons : numérotés.
        s = {}; s.mode = "replace"; s.a = "1"; s.b = "2";
        QCOMPARE(filetools::batchNames({"x1.txt", "x2.txt"}, s), (QStringList{"x2.txt", "x2 (2).txt"}));
        // Date de la photo.
        s = {}; s.a = "Été"; s.useDate = true;
        QCOMPARE(filetools::batchNames({"a.jpg"}, s, {QDateTime(QDate(2026, 7, 14), QTime(10, 5, 3))}).first(), QString("Été 2026-07-14 10.05.03.jpg"));
        QCOMPARE(filetools::exifDate(QByteArray("xxExif\0\0 2024:08:01 12:30:45\0", 30)).toString("yyyy-MM-dd HH:mm"), QString("2024-08-01 12:30"));
        QVERIFY(!filetools::exifDate("rien").isValid());
        QCOMPARE(filetools::reducedName("IMG.jpeg", "webp", "réduite"), QString("IMG-réduite.webp"));
        QCOMPARE(filetools::reducedSize(QSize(4000, 3000), 1920), QSize(1920, 1440));
        QCOMPARE(filetools::reducedSize(QSize(800, 600), 1920), QSize(800, 600));
        QVERIFY(filetools::thunderbirdCompose({"/a/b,c.pdf"}).contains("file:///a/b%2Cc.pdf"));
        QVERIFY(filetools::isOfficeDocument("R.DOCX") && !filetools::isOfficeDocument("a.jpg") && filetools::isImage("a.JPG"));
    }

    void renameManyAndUndo()
    {
        QTemporaryDir d;
        for (const char *n : {"a.txt", "b.txt"}) { QFile f(d.filePath(n)); QVERIFY(f.open(QIODevice::WriteOnly)); }
        FileOps ops;
        const QList<QUrl> urls{QUrl::fromLocalFile(d.filePath("a.txt")), QUrl::fromLocalFile(d.filePath("b.txt"))};
        // Permutation : a → b, b → a.
        QVERIFY(ops.renameMany(urls, {"b.txt", "a.txt"}));
        QVERIFY(QFile::exists(d.filePath("a.txt")) && QFile::exists(d.filePath("b.txt")));
        QVERIFY(ops.renameMany({QUrl::fromLocalFile(d.filePath("a.txt"))}, {"c.txt"}));
        QVERIFY(QFile::exists(d.filePath("c.txt")) && !QFile::exists(d.filePath("a.txt")));
        QVERIFY(ops.undoRename());
        QVERIFY(QFile::exists(d.filePath("a.txt")) && !QFile::exists(d.filePath("c.txt")));
        QCOMPARE(ops.renamePreview(urls, {{"mode", "number"}, {"a", "Doc"}}), (QStringList{"Doc 001.txt", "Doc 002.txt"}));
    }

    void reduceAndPdf()
    {
        QTemporaryDir d;
        QImage im(3000, 1500, QImage::Format_RGB32);
        im.fill(Qt::red);
        QVERIFY(im.save(d.filePath("p.jpg")));
        QVERIFY(im.save(d.filePath("q.png")));
        FileOps ops;
        QSignalSpy created(&ops, &FileOps::created);
        ops.reduceImages({QUrl::fromLocalFile(d.filePath("p.jpg")), QUrl::fromLocalFile(d.filePath("q.png"))}, 1280, "jpg");
        QVERIFY(created.wait(10000));
        QCOMPARE(created.first().first().toStringList().size(), 2);
        QCOMPARE(QImageReader(d.filePath(QString("p-%1.jpg").arg(QObject::tr("réduite")))).size(), QSize(1280, 640));
        created.clear();
        ops.convertToPdf({QUrl::fromLocalFile(d.filePath("p.jpg")), QUrl::fromLocalFile(d.filePath("q.png"))});
        QVERIFY(created.wait(10000));
        QCOMPARE(created.first().first().toStringList(), QStringList{"Photos.pdf"});
        QCOMPARE(ops.pdfPages(d.filePath("Photos.pdf")), 2);
    }
};

QTEST_MAIN(TestFiles)
#include "tst_files.moc"
