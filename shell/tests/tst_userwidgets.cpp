#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "userwidgets.h"

// Widgets personnels (ADR 0085).
class TestUserWidgets : public QObject
{
    Q_OBJECT
    QScopedPointer<QTemporaryDir> m_dir;

private Q_SLOTS:
    void init()
    {
        m_dir.reset(new QTemporaryDir);
        qputenv("XDG_DATA_HOME", m_dir->filePath(QStringLiteral("data")).toUtf8());
        qputenv("XDG_STATE_HOME", m_dir->filePath(QStringLiteral("state")).toUtf8());
    }
    void names()
    {
        QCOMPARE(UserWidgets::nameFor(QStringLiteral("Ma météo !")), QStringLiteral("ma-meteo"));
        QCOMPARE(UserWidgets::nameFor(QStringLiteral("../../etc/x")), QStringLiteral("etc-x"));
        QCOMPARE(UserWidgets::nameFor(QStringLiteral("—")), QString());
        UserWidgets w;
        for (const char *bad : {"", "../x", "a/b", "A", "a b", "a\n"})
            QVERIFY2(!w.install(QString::fromLatin1(bad), QStringLiteral("x")), bad);
    }
    void installFollowRemove()
    {
        UserWidgets studio, shell;   // deux programmes
        QSignalSpy spy(&shell, &UserWidgets::itemsChanged);
        QVERIFY(studio.install(QStringLiteral("ma-meteo"), QStringLiteral("un")));
        QTRY_COMPARE(shell.items().size(), 1);
        QCOMPARE(shell.items().constFirst().toMap().value(QStringLiteral("title")).toString(), QStringLiteral("Ma meteo"));
        QVERIFY(studio.install(QStringLiteral("ma-meteo"), QStringLiteral("Widget {\n    key: \"Ma météo\"\n}\n")));
        QTRY_COMPARE(shell.items().constFirst().toMap().value(QStringLiteral("title")).toString(), QStringLiteral("Ma météo"));
        for (const char *t : {"deux", "trois"}) {
            QVERIFY(studio.install(QStringLiteral("ma-meteo"), QString::fromLatin1(t)));
            QTRY_COMPARE(shell.items().constFirst().toMap().value(QStringLiteral("text")).toString(), QString::fromLatin1(t));
        }
        QVERIFY(studio.remove(QStringLiteral("ma-meteo")));
        QTRY_VERIFY(shell.items().isEmpty());
        QVERIFY(!QDir(m_dir->filePath(QStringLiteral("data/Trash/files"))).isEmpty());   // récupérable
    }
    // Deux arrêts juste après le chargement : pause ; ensuite, nouvel essai possible.
    void guardStopsAfterTwoCrashes()
    {
        for (int i = 0; i < 4; ++i) { UserWidgets w; QVERIFY(w.guard()); }   // aperçus : jamais comptés
        qputenv("VINX_SHELL_PROCESS", "1");
        { UserWidgets w; QVERIFY(w.guard()); QVERIFY(w.guard()); }
        { UserWidgets w; QVERIFY(w.guard()); }
        { UserWidgets w; QVERIFY(!w.guard()); }
        { UserWidgets w; QVERIFY(w.guard()); }
    }
};

QTEST_GUILESS_MAIN(TestUserWidgets)
#include "tst_userwidgets.moc"
