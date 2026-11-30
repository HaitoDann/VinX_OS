#pragma once

#include <QCoreApplication>
#include <QMap>
#include <QRegularExpression>
#include <QString>
#include <QStringList>

// Applications par défaut (ADR 0059) : fichiers mimeapps.list (norme freedesktop, lus aussi par
// KDE, GNOME, Firefox, LibreOffice) et ligne de commande « Ouvrir avec ». Fonctions pures, testées.
namespace mimeapps {

struct Category { const char *id; const char *label; QStringList mimes; };

// Les 7 catégories de Paramètres → Applications par défaut ; la première MIME sert à lister les candidats.
inline const QList<Category> &categories()
{
    static const QList<Category> c = {
        {"browser", QT_TRANSLATE_NOOP("DefaultApps", "Navigateur web"), {QStringLiteral("x-scheme-handler/https"), QStringLiteral("x-scheme-handler/http"), QStringLiteral("text/html")}},
        {"mail", QT_TRANSLATE_NOOP("DefaultApps", "Messagerie"), {QStringLiteral("x-scheme-handler/mailto")}},
        {"documents", QT_TRANSLATE_NOOP("DefaultApps", "Documents (Word, Writer)"), {QStringLiteral("application/vnd.oasis.opendocument.text"),
            QStringLiteral("application/vnd.openxmlformats-officedocument.wordprocessingml.document"), QStringLiteral("application/msword"), QStringLiteral("application/rtf")}},
        {"spreadsheets", QT_TRANSLATE_NOOP("DefaultApps", "Tableurs (Excel, Calc)"), {QStringLiteral("application/vnd.oasis.opendocument.spreadsheet"),
            QStringLiteral("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"), QStringLiteral("application/vnd.ms-excel"), QStringLiteral("text/csv")}},
        {"pdf", QT_TRANSLATE_NOOP("DefaultApps", "PDF"), {QStringLiteral("application/pdf")}},
        {"images", QT_TRANSLATE_NOOP("DefaultApps", "Images"), {QStringLiteral("image/jpeg"), QStringLiteral("image/png"), QStringLiteral("image/webp"), QStringLiteral("image/gif"),
            QStringLiteral("image/bmp"), QStringLiteral("image/tiff"), QStringLiteral("image/heic")}},
        {"media", QT_TRANSLATE_NOOP("DefaultApps", "Vidéos et musique"), {QStringLiteral("video/mp4"), QStringLiteral("video/x-matroska"), QStringLiteral("video/webm"),
            QStringLiteral("audio/mpeg"), QStringLiteral("audio/ogg"), QStringLiteral("audio/flac"), QStringLiteral("audio/x-wav")}},
    };
    return c;
}

// [Default Applications] d'un mimeapps.list : MIME → identifiants (« org.vinx.pdf.desktop »…), dans l'ordre.
inline QMap<QString, QStringList> readDefaults(const QString &text)
{
    QMap<QString, QStringList> out;
    bool in = false;
    for (const QString &raw : text.split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            in = line == QLatin1String("[Default Applications]");
            continue;
        }
        const int eq = line.indexOf(QLatin1Char('='));
        if (!in || eq <= 0 || line.startsWith(QLatin1Char('#')))
            continue;
        out.insert(line.left(eq).trimmed(), line.mid(eq + 1).split(QLatin1Char(';'), Qt::SkipEmptyParts));
    }
    return out;
}

// Texte du mimeapps.list avec « mime=desktopId; » pour chaque MIME, dans [Default Applications]
// (créée si besoin) ; le reste du fichier est conservé tel quel.
inline QString setDefaults(const QString &text, const QStringList &mimes, const QString &desktopId)
{
    QStringList lines = text.isEmpty() ? QStringList() : text.split(QLatin1Char('\n'));
    if (!lines.isEmpty() && lines.last().isEmpty())
        lines.removeLast();
    int start = -1, end = lines.size();
    for (int i = 0; i < lines.size(); ++i) {
        const QString l = lines[i].trimmed();
        if (l == QLatin1String("[Default Applications]"))
            start = i;
        else if (start >= 0 && l.startsWith(QLatin1Char('['))) {
            end = i;
            break;
        }
    }
    if (start < 0) {
        if (!lines.isEmpty())
            lines << QString();
        lines << QStringLiteral("[Default Applications]");
        start = lines.size() - 1;
        end = lines.size();
    }
    for (const QString &mime : mimes) {
        const QString entry = mime + QLatin1Char('=') + desktopId + QLatin1Char(';');
        bool done = false;
        for (int i = start + 1; i < end; ++i)
            if (lines[i].trimmed().startsWith(mime + QLatin1Char('='))) {
                lines[i] = entry;
                done = true;
                break;
            }
        if (!done) {
            // Après la dernière ligne non vide de la section.
            int at = end;
            while (at > start + 1 && lines[at - 1].trimmed().isEmpty())
                --at;
            lines.insert(at, entry);
            ++end;
        }
    }
    return lines.join(QLatin1Char('\n')) + QLatin1Char('\n');
}

// Exec d'un .desktop pour ouvrir « path » : %f %F %u %U remplacés par le fichier (ajouté à la fin
// s'il n'y a aucun code), les autres codes retirés.
inline QStringList execWithFile(const QStringList &execArgs, const QString &path)
{
    QStringList out;
    bool placed = false;
    static const QRegularExpression other(QStringLiteral("^%[dDnNickvm]$"));
    for (const QString &a : execArgs) {
        if (a == QLatin1String("%f") || a == QLatin1String("%F") || a == QLatin1String("%u") || a == QLatin1String("%U")) {
            if (!placed)
                out << path;
            placed = true;
        } else if (!other.match(a).hasMatch()) {
            out << QString(a).replace(QLatin1String("%%"), QLatin1String("%"));
        }
    }
    if (!placed)
        out << path;
    return out;
}

} // namespace mimeapps
