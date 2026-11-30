#pragma once

#include <QByteArray>
#include <QImage>
#include <QList>
#include <QPair>
#include <QString>

// Zone de notification (ADR 0057) : fonctions pures, testées.
namespace traypixmap {

struct Pixmap { int width = 0; int height = 0; QByteArray data; };

// IconPixmap (a(iiay)) : pixels ARGB32 en ordre réseau (gros-boutiste). On prend le plus proche de
// la taille voulue (au moins aussi grand si possible).
inline QImage toImage(const QList<Pixmap> &pixmaps, int wanted)
{
    const Pixmap *best = nullptr;
    for (const Pixmap &p : pixmaps) {
        if (p.width <= 0 || p.height <= 0 || p.data.size() < p.width * p.height * 4)
            continue;
        if (!best || (best->width < wanted && p.width > best->width) || (p.width >= wanted && p.width < best->width))
            best = &p;
    }
    if (!best)
        return {};
    QImage img(best->width, best->height, QImage::Format_ARGB32);
    const auto *src = reinterpret_cast<const uchar *>(best->data.constData());
    for (int y = 0; y < best->height; ++y) {
        auto *line = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < best->width; ++x) {
            const uchar *px = src + (y * best->width + x) * 4;
            line[x] = qRgba(px[1], px[2], px[3], px[0]);   // A R G B
        }
    }
    return img;
}

// Élément enregistré : « :1.42/org/ayatana/NotificationItem/x » ou « org.kde.foo » (chemin par défaut).
inline QPair<QString, QString> splitItem(const QString &item)
{
    const int slash = item.indexOf(QLatin1Char('/'));
    if (slash < 0)
        return {item, QStringLiteral("/StatusNotifierItem")};
    return {item.left(slash), item.mid(slash)};
}

} // namespace traypixmap
