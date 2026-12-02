#pragma once

#include <QByteArray>
#include <QCoreApplication>
#include <QLocale>
#include <QFileInfo>
#include <QRegularExpression>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <QtEndian>

// Fichiers d'application téléchargés (ADR 0063) : paquets Debian (.deb), AppImage et références
// Flatpak (.flatpakref). Analyses sans effet de bord, testées par tst_pkgfile.
namespace pkgfile {

// « deb », « appimage », « flatpakref » ou « » d'après l'extension.
inline QString kindOf(const QString &path)
{
    const QString lower = path.toLower();
    if (lower.endsWith(QLatin1String(".deb"))) return QStringLiteral("deb");
    if (lower.endsWith(QLatin1String(".appimage"))) return QStringLiteral("appimage");
    if (lower.endsWith(QLatin1String(".flatpakref"))) return QStringLiteral("flatpakref");
    return {};
}

// Champs de contrôle d'un paquet (« dpkg-deb -f fichier ») : Package, Version, Architecture,
// Maintainer, Homepage, Installed-Size, Description (première ligne → summary, suite → description).
inline QVariantMap parseDebControl(const QString &text)
{
    QVariantMap m;
    QString key;
    QStringList descLines;
    for (const QString &line : text.split(QLatin1Char('\n'))) {
        if (line.isEmpty())
            continue;
        if (line.startsWith(QLatin1Char(' ')) || line.startsWith(QLatin1Char('\t'))) {
            if (key == QLatin1String("Description")) {
                const QString t = line.trimmed();
                descLines << (t == QLatin1String(".") ? QString() : t);
            }
            continue;
        }
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon <= 0)
            continue;
        key = line.left(colon).trimmed();
        const QString value = line.mid(colon + 1).trimmed();
        if (key == QLatin1String("Description"))
            m.insert(QStringLiteral("summary"), value);
        else
            m.insert(key, value);
    }
    // Paragraphes : lignes jointes, « . » = nouveau paragraphe.
    QString desc;
    for (const QString &l : std::as_const(descLines)) {
        if (l.isEmpty())
            desc += QStringLiteral("\n\n");
        else
            desc += (desc.isEmpty() || desc.endsWith(QLatin1Char('\n')) ? QString() : QStringLiteral(" ")) + l;
    }
    m.insert(QStringLiteral("description"), desc.trimmed());
    // Éditeur : « Discord Inc. <support@discord.com> » → « Discord Inc. »
    QString maint = m.value(QStringLiteral("Maintainer")).toString();
    maint = maint.section(QLatin1Char('<'), 0, 0).trimmed();
    m.insert(QStringLiteral("publisher"), maint);
    return m;
}

// Paquets ajoutés en plus (« apt-get -s install ./fichier.deb ») : lignes « Inst nom … », sans le paquet lui-même.
inline QStringList simulatedExtras(const QString &aptOutput, const QString &self)
{
    QStringList out;
    static const QRegularExpression re(QStringLiteral("^Inst (\\S+)"), QRegularExpression::MultilineOption);
    auto it = re.globalMatch(aptOutput);
    while (it.hasNext()) {
        const QString name = it.next().captured(1).section(QLatin1Char(':'), 0, 0);
        if (name != self && !out.contains(name))
            out << name;
    }
    return out;
}

// Architecture du paquet installable sur ce système (« all » toujours ; amd64 accepte aussi i386 si activé,
// cas rare ignoré ici).
inline bool archCompatible(const QString &pkgArch, const QString &systemArch)
{
    return pkgArch.isEmpty() || pkgArch == QLatin1String("all") || pkgArch == systemArch;
}

// Comparaison de versions Debian simplifiée pour l'affichage (« Mettre à jour » / « Réinstaller ») :
// -1, 0 ou 1. L'installation elle-même est laissée à dpkg, qui décide pour de bon.
inline int compareVersions(const QString &a, const QString &b)
{
    static const QRegularExpression part(QStringLiteral("(\\d+|[^\\d]+)"));
    auto split = [](const QString &v) {
        QStringList out;
        auto it = part.globalMatch(v);
        while (it.hasNext()) out << it.next().captured(1);
        return out;
    };
    const QStringList x = split(a), y = split(b);
    for (int i = 0; i < qMax(x.size(), y.size()); ++i) {
        const QString p = i < x.size() ? x.at(i) : QString(), q = i < y.size() ? y.at(i) : QString();
        bool pn = false, qn = false;
        const qulonglong pv = p.toULongLong(&pn), qv = q.toULongLong(&qn);
        if (pn && qn) {
            if (pv != qv) return pv < qv ? -1 : 1;
        } else if (p != q) {
            // « ~ » avant tout (versions préliminaires), puis fin de chaîne, puis le reste.
            if (p.startsWith(QLatin1Char('~')) != q.startsWith(QLatin1Char('~'))) return p.startsWith(QLatin1Char('~')) ? -1 : 1;
            if (p.isEmpty() || q.isEmpty()) return p.isEmpty() ? -1 : 1;
            return p < q ? -1 : 1;
        }
    }
    return 0;
}

// « install », « update », « reinstall » ou « downgrade » selon la version déjà installée.
inline QString debAction(const QString &installedVersion, const QString &fileVersion)
{
    if (installedVersion.isEmpty()) return QStringLiteral("install");
    const int c = compareVersions(installedVersion, fileVersion);
    return c < 0 ? QStringLiteral("update") : c == 0 ? QStringLiteral("reinstall") : QStringLiteral("downgrade");
}

// Meilleure icône parmi les fichiers d'un paquet ou d'une AppImage (chemins relatifs, « ./usr/… » accepté) :
// hicolor la plus grande (scalable d'abord), puis pixmaps ; à taille égale, celle qui porte le nom attendu.
inline QString bestIcon(const QStringList &paths, const QString &hint)
{
    QString best;
    int bestScore = -1;
    const QString h = hint.toLower();
    for (QString p : paths) {
        p = p.trimmed();
        if (p.startsWith(QLatin1String("./"))) p = p.mid(2);
        const QString lower = p.toLower();
        if (!(lower.endsWith(QLatin1String(".png")) || lower.endsWith(QLatin1String(".svg"))))
            continue;
        int score = -1;
        static const QRegularExpression size(QStringLiteral("icons/hicolor/(\\d+)x\\d+/apps/"));
        const auto m = size.match(lower);
        if (lower.contains(QLatin1String("icons/hicolor/scalable/apps/"))) score = 2000;
        else if (m.hasMatch()) score = qMin(1024, m.captured(1).toInt());
        else if (lower.contains(QLatin1String("share/pixmaps/"))) score = 40;
        else if (!lower.contains(QLatin1Char('/'))) score = 30;          // racine d'une AppImage
        else continue;
        if (!h.isEmpty() && QFileInfo(lower).completeBaseName().contains(h)) score += 5000;
        if (score > bestScore) { bestScore = score; best = p; }
    }
    return best;
}

// Groupe [Desktop Entry] d'un fichier .desktop : Name, Comment, Icon, Categories (français préféré).
inline QVariantMap parseDesktopEntry(const QString &text, const QString &lang = QStringLiteral("fr"))
{
    QVariantMap m;
    bool inGroup = false;
    for (const QString &raw : text.split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('['))) { inGroup = line == QLatin1String("[Desktop Entry]"); continue; }
        if (!inGroup || line.startsWith(QLatin1Char('#'))) continue;
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0) continue;
        const QString key = line.left(eq).trimmed(), value = line.mid(eq + 1).trimmed();
        for (const char *k : {"Name", "Comment", "GenericName"}) {
            const QString base = QString::fromLatin1(k);
            if (key == base && !m.contains(base)) m.insert(base, value);
            if (key == base + QLatin1Char('[') + lang + QLatin1Char(']')) m.insert(base, value);   // remplace l'anglais
        }
        if (key == QLatin1String("Icon") || key == QLatin1String("Categories") || key == QLatin1String("X-AppImage-Version"))
            m.insert(key, value);
    }
    return m;
}

// Nom et version déduits du nom d'une AppImage : « krita-5.2.6-x86_64.AppImage » → Krita, 5.2.6.
inline QVariantMap appImageNameFromFile(const QString &fileName)
{
    QString base = QFileInfo(fileName).fileName();
    base.remove(QRegularExpression(QStringLiteral("\\.appimage$"), QRegularExpression::CaseInsensitiveOption));
    base.remove(QRegularExpression(QStringLiteral("[-_.](x86[-_]64|amd64|aarch64|arm64|i386|i686|armhf)$"), QRegularExpression::CaseInsensitiveOption));
    QString version;
    static const QRegularExpression ver(QStringLiteral("[-_ ]v?(\\d+(?:\\.\\d+)+[\\w.+~-]*)$"));
    const auto m = ver.match(base);
    if (m.hasMatch()) { version = m.captured(1); base = base.left(m.capturedStart()); }
    base.replace(QLatin1Char('_'), QLatin1Char(' ')).replace(QLatin1Char('-'), QLatin1Char(' '));
    base = base.simplified();
    if (!base.isEmpty() && base.at(0).isLower()) base[0] = base.at(0).toUpper();
    return {{QStringLiteral("name"), base}, {QStringLiteral("version"), version}};
}

// Taille de la partie ELF d'une AppImage (type 2) = début de son image squashfs.
// header : au moins les 64 premiers octets du fichier. 0 si ce n'est pas un ELF.
inline qint64 elfEnd(const QByteArray &header)
{
    if (header.size() < 64 || !header.startsWith("\x7f" "ELF"))
        return 0;
    const auto *d = reinterpret_cast<const uchar *>(header.constData());
    const bool is64 = d[4] == 2, little = d[5] == 1;
    auto u16 = [&](int o) { return little ? qFromLittleEndian<quint16>(d + o) : qFromBigEndian<quint16>(d + o); };
    auto u32 = [&](int o) { return little ? qFromLittleEndian<quint32>(d + o) : qFromBigEndian<quint32>(d + o); };
    auto u64 = [&](int o) { return little ? qFromLittleEndian<quint64>(d + o) : qFromBigEndian<quint64>(d + o); };
    if (is64)
        return qint64(u64(0x28)) + qint64(u16(0x3A)) * u16(0x3C);   // e_shoff + e_shentsize × e_shnum
    return qint64(u32(0x20)) + qint64(u16(0x2E)) * u16(0x30);
}

// Référence Flatpak (.flatpakref, format clé=valeur) : Name (identifiant), Title, Branch, Url, Homepage, Icon, Comment.
inline QVariantMap parseFlatpakRef(const QString &text)
{
    QVariantMap m;
    bool inGroup = false;
    for (const QString &raw : text.split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('['))) { inGroup = line == QLatin1String("[Flatpak Ref]"); continue; }
        const int eq = line.indexOf(QLatin1Char('='));
        if (!inGroup || eq <= 0) continue;
        const QString key = line.left(eq).trimmed();
        if (key != QLatin1String("GPGKey"))       // clé de signature : longue, inutile à l'affichage
            m.insert(key, line.mid(eq + 1).trimmed());
    }
    return m;
}

// Identifiant sûr pour les fichiers créés (« Krita 5 » → « krita-5 »).
inline QString slug(const QString &name)
{
    QString s = name.toLower();
    s.replace(QRegularExpression(QStringLiteral("[^a-z0-9]+")), QStringLiteral("-"));
    s.remove(QRegularExpression(QStringLiteral("^-+|-+$")));
    return s.isEmpty() ? QStringLiteral("application") : s.left(48);
}

// Taille lisible (« 98 Mo »).
inline QString humanSize(qint64 bytes)
{
    if (bytes < 1024 * 1024) return QCoreApplication::translate("LocalApps", "%1 Ko").arg(qMax<qint64>(1, bytes / 1024));
    if (bytes < 1024LL * 1024 * 1024) return QCoreApplication::translate("LocalApps", "%1 Mo").arg(bytes / (1024 * 1024));
    return QCoreApplication::translate("LocalApps", "%1 Go").arg(QLocale().toString(bytes / (1024.0 * 1024 * 1024), 'f', 1));
}

} // namespace pkgfile
