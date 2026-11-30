#include <QTest>
#include "desktopentry.h"
#include "mimeapps.h"

class TestDesktopEntry : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void parsesLocalizedName()
    {
        const QByteArray file = "[Desktop Entry]\nName=Files\nName[fr]=Fichiers\nIcon=system-file-manager\n"
                                "Exec=dolphin %u\n[Desktop Action new]\nName=Other\n";
        const DesktopEntry e = parseDesktopEntry(file, QStringLiteral("fr_FR"));
        QVERIFY(e.valid);
        QCOMPARE(e.name, QStringLiteral("Fichiers"));
        QCOMPARE(e.icon, QStringLiteral("system-file-manager"));
        QCOMPARE(e.exec, QStringLiteral("dolphin %u"));
    }
    void ignoresOtherSections()
    {
        const DesktopEntry e = parseDesktopEntry("[Desktop Action x]\nName=Nope\n");
        QVERIFY(!e.valid);
    }
    void stripsFieldCodes()
    {
        QCOMPARE(desktopExecArguments(QStringLiteral("firefox-esr %u")), QStringList{QStringLiteral("firefox-esr")});
        QCOMPARE(desktopExecArguments(QStringLiteral("\"/opt/my app/run\" --flag %F")),
                 (QStringList{QStringLiteral("/opt/my app/run"), QStringLiteral("--flag")}));
        QCOMPARE(desktopExecArguments(QStringLiteral("printf 100%%")), (QStringList{QStringLiteral("printf"), QStringLiteral("100%")}));
    }
    // Applications par défaut (ADR 0059).
    void mimeappsDefaults()
    {
        const QString text = QStringLiteral("[Added Associations]\ntext/plain=gedit.desktop;\n\n[Default Applications]\napplication/pdf=okular.desktop;org.vinx.viewer.desktop;\n");
        QCOMPARE(mimeapps::readDefaults(text).value("application/pdf"), QStringList({"okular.desktop", "org.vinx.viewer.desktop"}));
        const QString out = mimeapps::setDefaults(text, {"application/pdf", "image/png"}, QStringLiteral("org.vinx.viewer.desktop"));
        QVERIFY(out.contains(QStringLiteral("[Added Associations]\ntext/plain=gedit.desktop;")));
        const auto d = mimeapps::readDefaults(out);
        QCOMPARE(d.value("application/pdf").value(0), QStringLiteral("org.vinx.viewer.desktop"));
        QCOMPARE(d.value("image/png").value(0), QStringLiteral("org.vinx.viewer.desktop"));
        QCOMPARE(mimeapps::readDefaults(mimeapps::setDefaults({}, {"text/html"}, "firefox-esr.desktop")).value("text/html").value(0), QStringLiteral("firefox-esr.desktop"));
        QVERIFY(mimeapps::categories().size() == 7);
    }
    void execWithFile()
    {
        QCOMPARE(mimeapps::execWithFile({"gimp", "%U"}, "/a b.png"), QStringList({"gimp", "/a b.png"}));
        QCOMPARE(mimeapps::execWithFile({"app", "--x", "%i", "%c"}, "/f"), QStringList({"app", "--x", "/f"}));
    }
};

QTEST_GUILESS_MAIN(TestDesktopEntry)
#include "tst_desktopentry.moc"
