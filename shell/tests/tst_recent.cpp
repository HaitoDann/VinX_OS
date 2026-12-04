// « Reprendre où j'en étais » (ADR 0072) : lecture de recently-used.xbel.
#include "filesearch.h"

#include <QtTest>

class TestRecent : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void parse()
    {
        const QByteArray xbel =
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
            "<xbel version=\"1.0\">\n"
            " <bookmark href=\"file:///home/a/Documents/Vieux.odt\" added=\"2026-11-01T10:00:00Z\" modified=\"2026-11-01T10:00:00Z\" visited=\"2026-11-01T10:00:00Z\"/>\n"
            " <bookmark href=\"file:///home/a/Documents/Bilan%20trimestriel.odt\" added=\"2026-12-01T08:00:00Z\" modified=\"2026-12-04T09:30:00.123456Z\" visited=\"2026-12-04T09:30:00.123456Z\"/>\n"
            " <bookmark href=\"https://exemple.org/page\" added=\"2026-12-04T10:00:00Z\" modified=\"2026-12-04T10:00:00Z\"/>\n"
            " <bookmark href=\"file:///home/a/Images/photo.png\" added=\"2026-12-02T08:00:00Z\" modified=\"2026-12-02T08:00:00Z\"/>\n"
            "</xbel>\n";
        const auto list = FileSearch::parseRecent(xbel);
        QCOMPARE(list.size(), 3);   // l'adresse web est ignorée
        QCOMPARE(list.at(0).first, QStringLiteral("/home/a/Documents/Bilan trimestriel.odt"));
        QCOMPARE(list.at(1).first, QStringLiteral("/home/a/Images/photo.png"));
        QCOMPARE(list.at(2).first, QStringLiteral("/home/a/Documents/Vieux.odt"));
        QVERIFY(list.at(0).second > list.at(1).second);
    }
    void empty() { QVERIFY(FileSearch::parseRecent("pas du xml").isEmpty()); }
};

QTEST_GUILESS_MAIN(TestRecent)
#include "tst_recent.moc"
