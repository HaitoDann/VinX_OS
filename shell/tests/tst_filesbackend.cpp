#include <QtTest>

#include "devices.h"
#include "gvfs.h"
#include "trashspec.h"

// Fichiers sans KIO (ADR 0054) : corbeille freedesktop et appareils amovibles.
class TestFilesBackend : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void trash()
    {
        QTemporaryDir root;
        const QString trash = root.filePath(QStringLiteral("Trash"));
        QDir().mkpath(trash + QStringLiteral("/files"));
        QDir().mkpath(trash + QStringLiteral("/info"));
        QDir().mkpath(root.filePath(QStringLiteral("Documents")));
        // Élément « Mon CV.odt » supprimé de Documents (chemin encodé, comme l'écrivent KDE et GNOME).
        QFile f(trash + QStringLiteral("/files/Mon CV.odt"));
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("cv");
        f.close();
        QFile info(trash + QStringLiteral("/info/Mon CV.odt.trashinfo"));
        QVERIFY(info.open(QIODevice::WriteOnly));
        info.write("[Trash Info]\nPath=" + QUrl::toPercentEncoding(root.filePath(QStringLiteral("Documents/Mon CV.odt")), "/")
                   + "\nDeletionDate=2026-11-25T10:00:00\n");
        info.close();

        const auto items = trashspec::list(trash);
        QCOMPARE(items.size(), 1);
        QCOMPARE(items.first().originalPath, root.filePath(QStringLiteral("Documents/Mon CV.odt")));
        QCOMPARE(items.first().deleted.date(), QDate(2026, 11, 25));

        // La place est prise : restauré en « Mon CV (2).odt ».
        QFile taken(root.filePath(QStringLiteral("Documents/Mon CV.odt")));
        QVERIFY(taken.open(QIODevice::WriteOnly));
        taken.close();
        QCOMPARE(trashspec::restore(items.first()), root.filePath(QStringLiteral("Documents/Mon CV (2).odt")));
        QVERIFY(trashspec::list(trash).isEmpty());
        QVERIFY(!QFile::exists(trash + QStringLiteral("/info/Mon CV.odt.trashinfo")));
    }
    void emptyTrash()
    {
        QTemporaryDir root;
        const QString trash = root.filePath(QStringLiteral("Trash"));
        QDir().mkpath(trash + QStringLiteral("/files/dossier/sous"));
        QDir().mkpath(trash + QStringLiteral("/info"));
        QVERIFY(trashspec::empty(trash));
        QVERIFY(trashspec::list(trash).isEmpty());
    }
    void lsblk()
    {
        const QByteArray json = R"({"blockdevices":[
          {"path":"/dev/nvme0n1","label":null,"mountpoint":null,"rm":false,"hotplug":false,"type":"disk","fstype":null,"size":"238G",
           "children":[{"path":"/dev/nvme0n1p2","label":null,"mountpoint":"/","rm":false,"hotplug":false,"type":"part","fstype":"btrfs","size":"237G"}]},
          {"path":"/dev/sdb","label":null,"mountpoint":null,"rm":true,"hotplug":true,"type":"disk","fstype":null,"size":"29G",
           "children":[{"path":"/dev/sdb1","label":"CLE","mountpoint":null,"rm":true,"hotplug":true,"type":"part","fstype":"vfat","size":"29G"}]}]})";
        const QVariantList d = devices::parseLsblk(json);
        QCOMPARE(d.size(), 1);
        QCOMPARE(d.first().toMap().value(QStringLiteral("path")).toString(), QStringLiteral("/dev/sdb1"));
        QCOMPARE(d.first().toMap().value(QStringLiteral("label")).toString(), QStringLiteral("CLE"));
        QCOMPARE(devices::parseMountedAt(QStringLiteral("Mounted /dev/sdb1 at /media/vincent/CLE.\n")), QStringLiteral("/media/vincent/CLE"));
        QCOMPARE(devices::parseMountedAt(QStringLiteral("Error")), QString());
    }
    // Réseau et téléphones par gio/gvfs (ADR 0059).
    void gvfsMounts()
    {
        const QString out = QStringLiteral("Drive(0): SSD\n  Type: GProxyDrive\n"
                                           "Volume(0): Galaxy A52 -> mtp://SAMSUNG_Android_R58N/\n  Type: GProxyVolume\n"
                                           "Mount(0): Galaxy A52 -> mtp://SAMSUNG_Android_R58N/\n"
                                           "Mount(1): partage sur nas.local -> smb://nas.local/partage/\n"
                                           "Mount(2): CLE -> file:///media/v/CLE\n");
        const QVariantList l = gvfs::parseMountList(out);
        QCOMPARE(l.size(), 2);
        QCOMPARE(l[0].toMap().value("kind").toString(), QStringLiteral("phone"));
        QVERIFY(l[0].toMap().value("mounted").toBool());
        QCOMPARE(l[1].toMap().value("uri").toString(), QStringLiteral("smb://nas.local/partage/"));
        QCOMPARE(l[1].toMap().value("kind").toString(), QStringLiteral("network"));
    }
    void gvfsNetwork()
    {
        const QString out = QStringLiteral("network:///dnssd-nas\t0\t(mountable)\tstandard::display-name=NAS du salon standard::target-uri=smb://nas.local/\n"
                                           "network:///dnssd-nas2\t0\t(mountable)\tstandard::display-name=NAS du salon standard::target-uri=smb://nas.local/\n"
                                           "network:///printer\t0\t(mountable)\tstandard::display-name=Imprimante standard::target-uri=ipp://p/\n");
        const QVariantList l = gvfs::parseNetworkList(out);
        QCOMPARE(l.size(), 1);
        QCOMPARE(l[0].toMap().value("name").toString(), QStringLiteral("NAS du salon"));
        QCOMPARE(gvfs::parseLocalPath(QStringLiteral("display name: partage\nlocal path: /run/user/1000/gvfs/smb-share:server=nas,share=p\nuri: smb://nas/p/\n")),
                 QStringLiteral("/run/user/1000/gvfs/smb-share:server=nas,share=p"));
    }
    void gvfsAddress()
    {
        QCOMPARE(gvfs::normalizeAddress(QStringLiteral("nas.local/partage")), QStringLiteral("smb://nas.local/partage"));
        QCOMPARE(gvfs::normalizeAddress(QStringLiteral("\\\\NAS\\Photos")), QStringLiteral("smb://nas/Photos"));
        QCOMPARE(gvfs::normalizeAddress(QStringLiteral("sftp://serveur"), QStringLiteral("vincent")), QStringLiteral("sftp://vincent@serveur"));
        QVERIFY(gvfs::normalizeAddress(QStringLiteral("http://site")).isEmpty());
        QVERIFY(gvfs::normalizeAddress(QStringLiteral("")).isEmpty());
        QCOMPARE(gvfs::mountAnswers(QStringLiteral("smb://nas/p"), QStringLiteral("x"), {}), QByteArray("WORKGROUP\nx\n"));
        QCOMPARE(gvfs::mountAnswers(QStringLiteral("sftp://u@h"), QStringLiteral("x"), {}), QByteArray("x\n"));
    }
};

QTEST_GUILESS_MAIN(TestFilesBackend)
#include "tst_filesbackend.moc"
