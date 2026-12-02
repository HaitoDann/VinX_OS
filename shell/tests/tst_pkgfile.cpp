#include <QtTest>

#include "localapps.h"
#include "pkgfile.h"

// Fichiers d'application téléchargés (ADR 0063) : analyses, puis examen et ajout réels d'un petit
// .deb et d'une petite AppImage fabriqués pour le test (sans droits administrateur).
class TestPkgFile : public QObject
{
    Q_OBJECT
private:
    QTemporaryDir m_home;

    static bool run(const QString &program, const QStringList &args, const QString &dir = QString())
    {
        QProcess p;
        if (!dir.isEmpty()) p.setWorkingDirectory(dir);
        p.start(program, args);
        return p.waitForFinished(30000) && p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
    }
    static void write(const QString &path, const QByteArray &data)
    {
        QDir().mkpath(QFileInfo(path).path());
        QFile f(path);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(data);
    }
    // PNG minuscule (1×1) pour les icônes.
    static QByteArray png()
    {
        return QByteArray::fromBase64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==");
    }

private Q_SLOTS:
    void initTestCase()
    {
        // Dossier personnel isolé : les fichiers créés (~/Applications, lanceurs) restent dans le test.
        qputenv("HOME", m_home.path().toUtf8());
        qputenv("XDG_DATA_HOME", (m_home.path() + QStringLiteral("/.local/share")).toUtf8());
        qputenv("XDG_CONFIG_HOME", (m_home.path() + QStringLiteral("/.config")).toUtf8());
        qputenv("XDG_CACHE_HOME", (m_home.path() + QStringLiteral("/.cache")).toUtf8());
        QStandardPaths::setTestModeEnabled(false);
    }

    void kinds()
    {
        QCOMPARE(pkgfile::kindOf(QStringLiteral("/t/discord-0.0.76.deb")), QStringLiteral("deb"));
        QCOMPARE(pkgfile::kindOf(QStringLiteral("Krita.AppImage")), QStringLiteral("appimage"));
        QCOMPARE(pkgfile::kindOf(QStringLiteral("x.flatpakref")), QStringLiteral("flatpakref"));
        QCOMPARE(pkgfile::kindOf(QStringLiteral("x.pdf")), QString());
    }

    void debControl()
    {
        const QVariantMap m = pkgfile::parseDebControl(QStringLiteral(
            "Package: discord\nVersion: 0.0.76\nArchitecture: amd64\nMaintainer: Discord Inc. <support@discord.com>\n"
            "Installed-Size: 300000\nHomepage: https://discord.com\nDescription: Chat for Communities\n"
            " All-in-one voice and text chat.\n .\n Second paragraph.\n"));
        QCOMPARE(m.value(QStringLiteral("Package")).toString(), QStringLiteral("discord"));
        QCOMPARE(m.value(QStringLiteral("summary")).toString(), QStringLiteral("Chat for Communities"));
        QCOMPARE(m.value(QStringLiteral("publisher")).toString(), QStringLiteral("Discord Inc."));
        QCOMPARE(m.value(QStringLiteral("description")).toString(), QStringLiteral("All-in-one voice and text chat.\n\nSecond paragraph."));
    }

    void extrasAndVersions()
    {
        const QString sim = QStringLiteral("NOTE: This is only a simulation!\nInst libc++1 (16.0 Debian:13/stable [amd64])\n"
                                           "Inst discord (0.0.76 local-deb [amd64])\nConf libc++1\nInst libatomic1:amd64 (14.2)\n");
        QCOMPARE(pkgfile::simulatedExtras(sim, QStringLiteral("discord")), (QStringList{QStringLiteral("libc++1"), QStringLiteral("libatomic1")}));
        QVERIFY(pkgfile::archCompatible(QStringLiteral("all"), QStringLiteral("amd64")));
        QVERIFY(!pkgfile::archCompatible(QStringLiteral("arm64"), QStringLiteral("amd64")));
        QCOMPARE(pkgfile::compareVersions(QStringLiteral("0.0.75"), QStringLiteral("0.0.76")), -1);
        QCOMPARE(pkgfile::compareVersions(QStringLiteral("1.10"), QStringLiteral("1.9")), 1);
        QCOMPARE(pkgfile::compareVersions(QStringLiteral("2.0~rc1"), QStringLiteral("2.0")), -1);
        QCOMPARE(pkgfile::debAction(QString(), QStringLiteral("1")), QStringLiteral("install"));
        QCOMPARE(pkgfile::debAction(QStringLiteral("0.0.75"), QStringLiteral("0.0.76")), QStringLiteral("update"));
        QCOMPARE(pkgfile::debAction(QStringLiteral("0.0.76"), QStringLiteral("0.0.76")), QStringLiteral("reinstall"));
        QCOMPARE(pkgfile::debAction(QStringLiteral("0.0.77"), QStringLiteral("0.0.76")), QStringLiteral("downgrade"));
    }

    void icons()
    {
        const QStringList files{QStringLiteral("./usr/share/icons/hicolor/48x48/apps/discord.png"),
                                QStringLiteral("./usr/share/icons/hicolor/256x256/apps/discord.png"),
                                QStringLiteral("./usr/share/icons/hicolor/512x512/apps/other.png"),
                                QStringLiteral("./usr/share/pixmaps/discord.png"), QStringLiteral("./usr/bin/discord")};
        QCOMPARE(pkgfile::bestIcon(files, QStringLiteral("discord")), QStringLiteral("usr/share/icons/hicolor/256x256/apps/discord.png"));
        QCOMPARE(pkgfile::bestIcon(files, QString()), QStringLiteral("usr/share/icons/hicolor/512x512/apps/other.png"));
        QCOMPARE(pkgfile::bestIcon({QStringLiteral("AppRun"), QStringLiteral("krita.png"), QStringLiteral("krita.desktop")}, QStringLiteral("krita")),
                 QStringLiteral("krita.png"));
    }

    void desktopAndNames()
    {
        const QVariantMap d = pkgfile::parseDesktopEntry(QStringLiteral(
            "[Desktop Entry]\nName=Krita\nName[fr]=Krita FR\nComment=Digital Painting\nComment[fr]=Peinture numérique\nIcon=krita\n"
            "X-AppImage-Version=5.2.6\n[Desktop Action New]\nName=New\n"));
        QCOMPARE(d.value(QStringLiteral("Name")).toString(), QStringLiteral("Krita FR"));
        QCOMPARE(d.value(QStringLiteral("Comment")).toString(), QStringLiteral("Peinture numérique"));
        QCOMPARE(d.value(QStringLiteral("X-AppImage-Version")).toString(), QStringLiteral("5.2.6"));
        QVariantMap n = pkgfile::appImageNameFromFile(QStringLiteral("/home/u/Téléchargements/krita-5.2.6-x86_64.AppImage"));
        QCOMPARE(n.value(QStringLiteral("name")).toString(), QStringLiteral("Krita"));
        QCOMPARE(n.value(QStringLiteral("version")).toString(), QStringLiteral("5.2.6"));
        n = pkgfile::appImageNameFromFile(QStringLiteral("Obsidian-1.7.7.AppImage"));
        QCOMPARE(n.value(QStringLiteral("name")).toString(), QStringLiteral("Obsidian"));
        QCOMPARE(pkgfile::slug(QStringLiteral("Krita FR 5")), QStringLiteral("krita-fr-5"));
        const QVariantMap r = pkgfile::parseFlatpakRef(QStringLiteral("[Flatpak Ref]\nName=org.kde.krita\nTitle=Krita\nBranch=stable\n"
                                                                      "Url=https://dl.flathub.org/repo/\nGPGKey=AAAA\n"));
        QCOMPARE(r.value(QStringLiteral("Name")).toString(), QStringLiteral("org.kde.krita"));
        QVERIFY(!r.contains(QStringLiteral("GPGKey")));
    }

    void elf()
    {
        QFile f(QStringLiteral("/bin/true"));
        QVERIFY(f.open(QIODevice::ReadOnly));
        QCOMPARE(pkgfile::elfEnd(f.read(64)), f.size());   // un exécutable ordinaire se termine par ses en-têtes de sections
        QCOMPARE(pkgfile::elfEnd(QByteArray(64, 'x')), qint64(0));
    }

    // Vrai paquet : nom du lanceur, icône extraite, version installée absente.
    void inspectDeb()
    {
        if (QStandardPaths::findExecutable(QStringLiteral("dpkg-deb")).isEmpty())
            QSKIP("dpkg-deb absent");
        const QString root = m_home.path() + QStringLiteral("/build/pkg");
        write(root + QStringLiteral("/DEBIAN/control"),
              "Package: vinx-essai-paquet\nVersion: 1.2.3\nArchitecture: all\nMaintainer: Essai VinX <essai@example.org>\n"
              "Description: Paquet d'essai\n Description longue.\n");
        write(root + QStringLiteral("/usr/share/applications/vinx-essai.desktop"),
              "[Desktop Entry]\nType=Application\nName=Essai VinX\nComment=Application d'essai\nIcon=vinx-essai\nExec=true\n");
        write(root + QStringLiteral("/usr/share/icons/hicolor/64x64/apps/vinx-essai.png"), png());
        const QString deb = m_home.path() + QStringLiteral("/essai_1.2.3_all.deb");
        QVERIFY(run(QStringLiteral("dpkg-deb"), {QStringLiteral("--root-owner-group"), QStringLiteral("--build"), root, deb}));

        LocalApps apps;
        apps.inspect(deb);
        QTRY_VERIFY_WITH_TIMEOUT(!apps.inspecting(), 60000);
        const QVariantMap i = apps.info();
        QCOMPARE(i.value(QStringLiteral("kind")).toString(), QStringLiteral("deb"));
        QCOMPARE(i.value(QStringLiteral("package")).toString(), QStringLiteral("vinx-essai-paquet"));
        QCOMPARE(i.value(QStringLiteral("name")).toString(), QStringLiteral("Essai VinX"));
        QCOMPARE(i.value(QStringLiteral("version")).toString(), QStringLiteral("1.2.3"));
        QCOMPARE(i.value(QStringLiteral("publisher")).toString(), QStringLiteral("Essai VinX"));
        QCOMPARE(i.value(QStringLiteral("action")).toString(), QStringLiteral("install"));
        QVERIFY(i.value(QStringLiteral("compatible")).toBool());
        const QString icon = QUrl(i.value(QStringLiteral("iconUrl")).toString()).toLocalFile();
        QVERIFY2(QFileInfo::exists(icon), qPrintable(icon));
        QFile f(icon);
        QVERIFY(f.open(QIODevice::ReadOnly));
        QCOMPARE(f.readAll(), png());
    }

    // Vraie AppImage (exécutable + image squashfs) : lue sans être exécutée, puis ajoutée aux applications.
    void appImage()
    {
        if (QStandardPaths::findExecutable(QStringLiteral("mksquashfs")).isEmpty() || QStandardPaths::findExecutable(QStringLiteral("unsquashfs")).isEmpty())
            QSKIP("squashfs-tools absent");
        const QString root = m_home.path() + QStringLiteral("/build/appdir");
        write(root + QStringLiteral("/peinture.desktop"),
              "[Desktop Entry]\nType=Application\nName=Peinture Essai\nComment=Dessin\nIcon=peinture\nCategories=Graphics;\n"
              "X-AppImage-Version=2.1\nExec=AppRun\n");
        write(root + QStringLiteral("/peinture.png"), png());
        QVERIFY(QFile::link(QStringLiteral("peinture.png"), root + QStringLiteral("/.DirIcon")));
        const QString sq = m_home.path() + QStringLiteral("/build/image.squashfs");
        QVERIFY(run(QStringLiteral("mksquashfs"), {root, sq, QStringLiteral("-noappend"), QStringLiteral("-quiet")}));
        const QString downloads = m_home.path() + QStringLiteral("/Downloads");
        QDir().mkpath(downloads);
        const QString app = downloads + QStringLiteral("/Peinture-2.1-x86_64.AppImage");
        {
            QFile out(app), elf(QStringLiteral("/bin/true")), img(sq);
            QVERIFY(out.open(QIODevice::WriteOnly) && elf.open(QIODevice::ReadOnly) && img.open(QIODevice::ReadOnly));
            out.write(elf.readAll());
            out.write(img.readAll());
        }

        LocalApps apps;
        apps.inspect(app);
        QTRY_VERIFY_WITH_TIMEOUT(!apps.inspecting(), 60000);
        QVariantMap i = apps.info();
        QCOMPARE(i.value(QStringLiteral("name")).toString(), QStringLiteral("Peinture Essai"));
        QCOMPARE(i.value(QStringLiteral("version")).toString(), QStringLiteral("2.1"));
        QCOMPARE(i.value(QStringLiteral("summary")).toString(), QStringLiteral("Dessin"));
        QVERIFY(!i.value(QStringLiteral("iconUrl")).toString().isEmpty());

        apps.install();
        QCOMPARE(apps.state(), QStringLiteral("done"));
        const QString dest = m_home.path() + QStringLiteral("/Applications/Peinture-2.1-x86_64.AppImage");
        QVERIFY(QFileInfo(dest).isExecutable());
        QVERIFY(!QFileInfo::exists(app));                              // déplacée depuis Téléchargements
        QCOMPARE(apps.installedDesktopId(), QStringLiteral("vinx-appimage-peinture-essai"));
        QFile desk(m_home.path() + QStringLiteral("/.local/share/applications/vinx-appimage-peinture-essai.desktop"));
        QVERIFY(desk.open(QIODevice::ReadOnly));
        const QString text = QString::fromUtf8(desk.readAll());
        QVERIFY(text.contains(QStringLiteral("Exec=\"") + dest + QStringLiteral("\" %U")));
        QVERIFY(text.contains(QStringLiteral("Categories=Graphics;")));
        QCOMPARE(apps.installed().size(), 1);
        QCOMPARE(apps.installed().first().toMap().value(QStringLiteral("name")).toString(), QStringLiteral("Peinture Essai"));

        // Rouverte : déjà ajoutée. Puis supprimée : fichier, lanceur et icône retirés.
        apps.inspect(dest);
        QTRY_VERIFY_WITH_TIMEOUT(!apps.inspecting(), 60000);
        QCOMPARE(apps.info().value(QStringLiteral("action")).toString(), QStringLiteral("added"));
        apps.remove(QStringLiteral("appimage"), dest, QStringLiteral("Peinture Essai"));
        QVERIFY(!QFileInfo::exists(dest));
        QVERIFY(!desk.exists());
        QCOMPARE(apps.installed().size(), 0);
    }
};

QTEST_GUILESS_MAIN(TestPkgFile)
#include "tst_pkgfile.moc"
