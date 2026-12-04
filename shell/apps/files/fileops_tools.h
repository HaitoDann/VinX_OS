#pragma once

// Outils du quotidien de Fichiers (ADR 0067) : logique pure, testée (tst_filetools).
// Conversion en PDF, réduction d'images, renommage par lot, envoi par e-mail.
#include <QDateTime>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSize>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QUrl>

namespace filetools {

inline QString suffixOf(const QString &name) { return QFileInfo(name).suffix().toLower(); }

// Documents que LibreOffice sait convertir en PDF.
inline bool isOfficeDocument(const QString &name)
{
    static const QSet<QString> ext = {QStringLiteral("doc"), QStringLiteral("docx"), QStringLiteral("odt"), QStringLiteral("rtf"),
        QStringLiteral("txt"), QStringLiteral("xls"), QStringLiteral("xlsx"), QStringLiteral("ods"), QStringLiteral("csv"),
        QStringLiteral("ppt"), QStringLiteral("pptx"), QStringLiteral("odp"), QStringLiteral("odg")};
    return ext.contains(suffixOf(name));
}

// Images que Qt lit sans module supplémentaire.
inline bool isImage(const QString &name)
{
    static const QSet<QString> ext = {QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("png"), QStringLiteral("webp"),
        QStringLiteral("bmp"), QStringLiteral("gif"), QStringLiteral("tif"), QStringLiteral("tiff")};
    return ext.contains(suffixOf(name));
}

// Copie réduite : « IMG.jpg » → « IMG-réduite.jpg » (ou autre format : « IMG-réduite.webp »).
inline QString reducedName(const QString &name, const QString &format, const QString &tag)
{
    const QFileInfo fi(name);
    const QString ext = format.isEmpty() ? fi.suffix() : format;
    return fi.completeBaseName() + QLatin1Char('-') + tag + QLatin1Char('.') + ext;
}

// Dimensions réduites : le côté le plus long ramené à maxSide (jamais agrandi).
inline QSize reducedSize(QSize s, int maxSide)
{
    if (maxSide <= 0 || qMax(s.width(), s.height()) <= maxSide)
        return s;
    return s.scaled(maxSide, maxSide, Qt::KeepAspectRatio);
}

// Date de prise de vue : chaîne EXIF « AAAA:MM:JJ HH:MM:SS » (ASCII dans l'en-tête JPEG).
inline QDateTime exifDate(const QByteArray &head)
{
    static const QRegularExpression re(QStringLiteral("(\\d{4}):(\\d{2}):(\\d{2}) (\\d{2}):(\\d{2}):(\\d{2})"));
    const auto m = re.match(QString::fromLatin1(head));
    if (!m.hasMatch())
        return {};
    const QDateTime d = QDateTime::fromString(m.captured(0), QStringLiteral("yyyy:MM:dd HH:mm:ss"));
    return d.isValid() && d.date().year() > 1980 ? d : QDateTime();
}

// Renommage par lot. Modes : "number" (nom + numéro, ou date), "replace" (remplacer a par b),
// "add" (a avant, b après). L'extension est toujours conservée. digits : 0 = « 1, 2 », 3 = « 001 ».
// dates : date de chaque fichier (mode "number" avec useDate). Les doublons sont numérotés.
struct RenameSpec {
    QString mode = QStringLiteral("number");
    QString a, b;
    int digits = 3;
    int start = 1;
    bool useDate = false;
};

inline QStringList batchNames(const QStringList &names, const RenameSpec &s, const QList<QDateTime> &dates = {})
{
    QStringList out;
    QSet<QString> used;
    const int width = s.digits > 0 ? qMax(s.digits, int(QString::number(s.start + names.size() - 1).size())) : 0;
    for (int i = 0; i < names.size(); ++i) {
        const QFileInfo fi(names[i]);
        const QString ext = fi.suffix().isEmpty() ? QString() : QLatin1Char('.') + fi.suffix();
        QString base = fi.suffix().isEmpty() ? names[i] : fi.completeBaseName();
        if (s.mode == QLatin1String("replace")) {
            if (!s.a.isEmpty())
                base.replace(s.a, s.b, Qt::CaseInsensitive);
        } else if (s.mode == QLatin1String("add")) {
            base = s.a + base + s.b;
        } else {
            const QString prefix = s.a.trimmed();
            QString tail;
            if (s.useDate && i < dates.size() && dates[i].isValid())
                tail = dates[i].toString(QStringLiteral("yyyy-MM-dd HH.mm.ss"));
            else
                tail = QStringLiteral("%1").arg(s.start + i, width, 10, QLatin1Char('0'));
            base = prefix.isEmpty() ? tail : prefix + QLatin1Char(' ') + tail;
        }
        base = base.trimmed();
        base.remove(QLatin1Char('/'));
        if (base.isEmpty())
            base = fi.completeBaseName();
        QString n = base + ext;
        for (int k = 2; used.contains(n.toLower()); ++k)
            n = QStringLiteral("%1 (%2)%3").arg(base).arg(k).arg(ext);
        used.insert(n.toLower());
        out << n;
    }
    return out;
}

// Thunderbird : -compose "attachment='file:///a,file:///b'" (virgules encodées dans les adresses).
inline QString thunderbirdCompose(const QStringList &paths)
{
    QStringList urls;
    for (const QString &p : paths)
        urls << QString::fromUtf8(QUrl::fromLocalFile(p).toEncoded()).replace(QLatin1Char(','), QLatin1String("%2C"))
                    .replace(QLatin1Char('\''), QLatin1String("%27"));
    return QStringLiteral("attachment='%1'").arg(urls.join(QLatin1Char(',')));
}

} // namespace filetools
