#pragma once

#include <QFile>
#include <QPainter>
#include <QPdfDocument>
#include <QQuickImageProvider>
#include <QStringConverter>
#include <QUrl>
#include <QUrlQuery>

// Aperçu rapide (Espace, ADR 0060) : pages PDF rendues à la taille demandée.
// Adresse : image://quicklook/<chemin encodé>?page=N
class QuickLookProvider : public QQuickImageProvider
{
public:
    QuickLookProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

    QImage requestImage(const QString &id, QSize *size, const QSize &requested) override
    {
        const QUrl u(id);
        const QString path = QUrl::fromPercentEncoding(u.path().toUtf8());
        const int page = QUrlQuery(u).queryItemValue(QStringLiteral("page")).toInt();
        QPdfDocument doc;
        doc.load(path);
        if (doc.status() != QPdfDocument::Status::Ready || page < 0 || page >= doc.pageCount())
            return {};
        const QSizeF pt = doc.pagePointSize(page);
        const int h = requested.height() > 0 ? requested.height() : 1200;
        const QSize px(qRound(pt.width() * h / pt.height()), h);
        // Page sur fond blanc (le rendu PDF est transparent hors du contenu).
        QImage img(px, QImage::Format_RGB32);
        img.fill(Qt::white);
        QPainter(&img).drawImage(0, 0, doc.render(page, px));
        if (size)
            *size = img.size();
        return img;
    }

    static int pageCount(const QString &path)
    {
        QPdfDocument doc;
        doc.load(path);
        return doc.status() == QPdfDocument::Status::Ready ? doc.pageCount() : 0;
    }
};

// Début d'un fichier texte (64 Ko), ou "" s'il n'est pas lisible comme du texte UTF-8.
inline QString quickLookText(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    const QByteArray data = f.read(64 * 1024);
    if (data.contains('\0'))
        return {};
    auto dec = QStringDecoder(QStringDecoder::Utf8);
    QString text = dec(data);
    if (dec.hasError() && f.size() <= 64 * 1024)
        return {};
    return text;
}
