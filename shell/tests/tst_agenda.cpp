#include <QtTest>

#include "icsparse.h"

// Agenda (ADR 0060) : lecture iCalendar, répétitions, écriture du calendrier local.
class TestAgenda : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void parseEvents()
    {
        const QString text = QStringLiteral(
            "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Réunion d'équipe\\, visio\r\nDTSTART:20261201T150000\r\n"
            "DTEND:20261201T160000\r\nLOCATION:Salle\r\n  B\r\nBEGIN:VALARM\r\nSUMMARY:rappel\r\nEND:VALARM\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:Anniversaire Léa\r\nDTSTART;VALUE=DATE:19900904\r\nRRULE:FREQ=YEARLY\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:c\r\nSUMMARY:Sport\r\nDTSTART:20261102T180000\r\nRRULE:FREQ=WEEKLY;COUNT=3\r\nEXDATE:20261109T180000\r\nEND:VEVENT\r\n"
            "END:VCALENDAR\r\n");
        const QList<ics::Event> ev = ics::parse(text);
        QCOMPARE(ev.size(), 3);
        QCOMPARE(ev[0].summary, QStringLiteral("Réunion d'équipe, visio"));
        QCOMPARE(ev[0].location, QStringLiteral("Salle B"));
        QVERIFY(ev[1].allDay);
        QCOMPARE(ev[1].end, ev[1].start.addDays(1));
        QCOMPARE(ev[2].end, ev[2].start.addSecs(3600));

        const auto dec = ics::occurrences(ev, QDateTime(QDate(2026, 12, 1), QTime(0, 0)), QDateTime(QDate(2026, 12, 2), QTime(0, 0)));
        QCOMPARE(dec.size(), 1);
        const auto sept = ics::occurrences(ev, QDateTime(QDate(2027, 9, 4), QTime(0, 0)), QDateTime(QDate(2027, 9, 5), QTime(0, 0)));
        QCOMPARE(sept.size(), 1);
        QCOMPARE(sept[0].start.date(), QDate(2027, 9, 4));
        const auto nov = ics::occurrences(ev, QDateTime(QDate(2026, 11, 1), QTime(0, 0)), QDateTime(QDate(2026, 12, 1), QTime(0, 0)));
        QCOMPARE(nov.size(), 2);   // 2 et 16 novembre (9 exclu, 3 occurrences au total)
        QCOMPARE(nov[1].start.date(), QDate(2026, 11, 16));
    }
    void utcAndZone()
    {
        const QDateTime utc = ics::parseDate({}, QStringLiteral("20260701T120000Z"));
        QCOMPARE(utc.toUTC().time(), QTime(12, 0));
        const QDateTime paris = ics::parseDate(QStringLiteral("TZID=Europe/Paris"), QStringLiteral("20260701T120000"));
        QCOMPARE(paris.toUTC().time(), QTime(10, 0));
    }
    void roundTrip()
    {
        ics::Event e;
        e.uid = QStringLiteral("x@vinx");
        e.summary = QStringLiteral("Dentiste; contrôle");
        e.start = QDateTime(QDate(2026, 12, 1), QTime(18, 30));
        e.end = e.start.addSecs(1800);
        const QList<ics::Event> back = ics::parse(ics::serialize({e}));
        QCOMPARE(back.size(), 1);
        QCOMPARE(back[0].summary, e.summary);
        QCOMPARE(back[0].start, e.start);
        QCOMPARE(ics::normalizeUrl(QStringLiteral("webcal://cal.example/a.ics")), QStringLiteral("https://cal.example/a.ics"));
        QVERIFY(ics::normalizeUrl(QStringLiteral("file:///etc/passwd")).isEmpty());
    }
};

QTEST_GUILESS_MAIN(TestAgenda)
#include "tst_agenda.moc"
