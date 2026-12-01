#pragma once

#include <algorithm>

#include <QFile>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QString>
#include <QStringList>

// Lecture minimale d'un fichier .desktop (section [Desktop Entry]).
struct DesktopEntry {
    bool valid = false;
    QString name;
    QString icon;
    QString exec;
    QString genericName;
    QString keywords;
    bool hidden = false;   // NoDisplay=true ou Hidden=true
    bool deleted = false;  // Hidden=true : entrée supprimée (masque une entrée système)
    QStringList mimeTypes; // types de fichiers que l'application sait ouvrir
    QStringList categories; // Categories= (lanceur, ADR 0061)
};

inline DesktopEntry parseDesktopEntry(const QByteArray &content, const QString &lang = QLocale().name())
{
    DesktopEntry e;
    const QString shortLang = lang.section(QLatin1Char('_'), 0, 0);
    QString nameLang, nameShort;
    bool inEntry = false;
    for (const QByteArray &raw : content.split('\n')) {
        const QString line = QString::fromUtf8(raw).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            inEntry = line == QLatin1String("[Desktop Entry]");
            continue;
        }
        if (!inEntry || line.startsWith(QLatin1Char('#')))
            continue;
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq < 0)
            continue;
        const QString key = line.left(eq).trimmed();
        const QString value = line.mid(eq + 1).trimmed();
        if (key == QLatin1String("Name")) e.name = value;
        else if (key == QStringLiteral("Name[%1]").arg(lang)) nameLang = value;
        else if (key == QStringLiteral("Name[%1]").arg(shortLang)) nameShort = value;
        else if (key == QLatin1String("Icon")) e.icon = value;
        else if (key == QLatin1String("Exec")) e.exec = value;
        else if (key == QLatin1String("GenericName") || key == QStringLiteral("GenericName[%1]").arg(shortLang)) e.genericName = value;
        else if (key == QLatin1String("Keywords") || key == QStringLiteral("Keywords[%1]").arg(shortLang)) e.keywords = value;
        else if ((key == QLatin1String("NoDisplay") || key == QLatin1String("Hidden")) && value == QLatin1String("true")) {
            e.hidden = true;
            e.deleted = e.deleted || key == QLatin1String("Hidden");
        }
        else if (key == QLatin1String("MimeType")) e.mimeTypes = value.split(QLatin1Char(';'), Qt::SkipEmptyParts);
        else if (key == QLatin1String("Categories")) e.categories = value.split(QLatin1Char(';'), Qt::SkipEmptyParts);
    }
    if (!nameLang.isEmpty()) e.name = nameLang;
    else if (!nameShort.isEmpty()) e.name = nameShort;
    e.valid = !e.name.isEmpty();
    return e;
}

// Ligne de commande issue de Exec, sans les codes de champ (%f, %U, %i…).
inline QStringList desktopExecArguments(const QString &exec)
{
    QStringList args = QProcess::splitCommand(exec);
    static const QRegularExpression field(QStringLiteral("^%[fFuUdDnNickvm]$"));
    args.erase(std::remove_if(args.begin(), args.end(), [](const QString &a) { return field.match(a).hasMatch(); }), args.end());
    for (QString &a : args)
        a.replace(QLatin1String("%%"), QLatin1String("%"));
    return args;
}
