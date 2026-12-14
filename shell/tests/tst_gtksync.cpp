#include <QtTest>

#include "fileops_archive.h"
#include "gtksync.h"

// Réglages GTK écrits par VinX et noms d'archives de Fichiers (ADR 0052).
class TestGtkSync : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void settings()
    {
        const QString light = gtksync::settingsIni(false);
        QVERIFY(light.startsWith(QLatin1String("[Settings]\n")));
        QVERIFY(light.contains(QLatin1String("gtk-application-prefer-dark-theme=false")));
        QVERIFY(light.contains(QLatin1String("gtk-cursor-theme-name=vinx-cursors")));
        QVERIFY(gtksync::settingsIni(true).contains(QLatin1String("prefer-dark-theme=true")));
    }
    void css()
    {
        const QString c = gtksync::css(QStringLiteral("#10DD8C"), QStringLiteral("#06130D"));
        QVERIFY(c.startsWith(QString::fromUtf8(gtksync::blockBegin())));
        QVERIFY(c.contains(QLatin1String("@define-color accent_bg_color #10DD8C;")));
        QVERIFY(c.contains(QLatin1String("@define-color accent_fg_color #06130D;")));
        // Gris VinX neutres et billes VinX (ADR 0077).
        QVERIFY(c.contains(QLatin1String("@define-color window_bg_color #FBFCFC;")));
        QVERIFY(!c.contains(QStringLiteral("%") + QStringLiteral("8")));
        QVERIFY(gtksync::css(QStringLiteral("#10DD8C"), QStringLiteral("#06130D"), true)
                    .contains(QLatin1String("@define-color window_bg_color #1A1F1D;")));
        QVERIFY(gtksync::settingsIni(false).contains(QLatin1String("gtk-decoration-layout=:minimize,maximize,close")));
    }
    void merge()
    {
        const QString block = gtksync::css(QStringLiteral("#10DD8C"), QStringLiteral("#06130D"));
        // Fichier de KDE avec les billes : conservé, bloc ajouté à la fin.
        const QString kde = QStringLiteral("@import 'colors.css';\n/* billes */\n");
        const QString once = gtksync::merge(kde, block);
        QVERIFY(once.startsWith(kde));
        QVERIFY(once.endsWith(block));
        // Deuxième passage : remplacé, pas dupliqué.
        const QString block2 = gtksync::css(QStringLiteral("#2E9BFF"), QStringLiteral("#04121F"));
        const QString twice = gtksync::merge(once, block2);
        QCOMPARE(twice.count(QString::fromUtf8(gtksync::blockBegin())), 1);
        QVERIFY(twice.contains(QLatin1String("#2E9BFF")) && !twice.contains(QLatin1String("#10DD8C")));
        // Ancienne feuille entièrement VinX : remplacée.
        QCOMPARE(gtksync::merge(QString::fromUtf8(gtksync::marker()) + QStringLiteral("\nx\n"), block), block);
    }
    void firefox()
    {
        const QString mine = QStringLiteral("user_pref(\"a\", 1);\n");
        const QString once = gtksync::mergeFirefox(mine);
        QVERIFY(once.startsWith(mine));
        QVERIFY(once.contains(QLatin1String("non-native-titlebar-buttons.enabled\", false")));
        QCOMPARE(gtksync::mergeFirefox(once), once);
        const QString css = gtksync::mergeFirefoxCss(QStringLiteral("/* perso */\n"));
        QVERIFY(css.startsWith(QLatin1String("/* perso */")) && css.contains(QLatin1String(".titlebar-close")));
        QCOMPARE(gtksync::mergeFirefoxCss(css), css);
    }
    void accent()
    {
        QCOMPARE(gtksync::adwaitaAccent(QStringLiteral("vert")), QStringLiteral("green"));
        QCOMPARE(gtksync::adwaitaAccent(QStringLiteral("lagon")), QStringLiteral("blue"));
        QCOMPARE(gtksync::adwaitaAccent(QStringLiteral("inconnu")), QStringLiteral("green"));
    }
    void archives()
    {
        QCOMPARE(archive::stem(QStringLiteral("photos.zip")), QStringLiteral("photos"));
        QCOMPARE(archive::stem(QStringLiteral("Sauvegarde.TAR.GZ")), QStringLiteral("Sauvegarde"));
        QCOMPARE(archive::stem(QStringLiteral("a.tar.xz")), QStringLiteral("a"));
        QCOMPARE(archive::stem(QStringLiteral("notes.txt")), QString());
        QCOMPARE(archive::stem(QStringLiteral(".zip")), QString());
    }
};

QTEST_GUILESS_MAIN(TestGtkSync)
#include "tst_gtksync.moc"
