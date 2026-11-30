#include <QtTest>

#include "traypixmap.h"

// Zone de notification (ADR 0057) : icônes en pixels et adresses des éléments.
class TestTrayPixmap : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void pixmap()
    {
        // 2 × 1 pixels, ARGB en ordre réseau : rouge opaque puis vert à moitié transparent.
        traypixmap::Pixmap small{2, 1, QByteArray("\xff\xff\x00\x00\x80\x00\xff\x00", 8)};
        traypixmap::Pixmap big{4, 4, QByteArray(64, '\xff')};
        QImage img = traypixmap::toImage({small}, 22);
        QCOMPARE(img.size(), QSize(2, 1));
        QCOMPARE(img.pixelColor(0, 0), QColor(255, 0, 0, 255));
        QCOMPARE(img.pixelColor(1, 0).alpha(), 128);
        QCOMPARE(traypixmap::toImage({small, big}, 4).size(), QSize(4, 4));   // la plus proche, au moins aussi grande
        QVERIFY(traypixmap::toImage({traypixmap::Pixmap{8, 8, QByteArray(4, 0)}}, 8).isNull());   // données tronquées
    }
    void splitItem()
    {
        QCOMPARE(traypixmap::splitItem(QStringLiteral(":1.42/org/ayatana/NotificationItem/nm")),
                 qMakePair(QStringLiteral(":1.42"), QStringLiteral("/org/ayatana/NotificationItem/nm")));
        QCOMPARE(traypixmap::splitItem(QStringLiteral("org.kde.kdeconnect")),
                 qMakePair(QStringLiteral("org.kde.kdeconnect"), QStringLiteral("/StatusNotifierItem")));
    }
};

QTEST_GUILESS_MAIN(TestTrayPixmap)
#include "tst_traypixmap.moc"
