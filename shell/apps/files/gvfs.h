#pragma once

#include <QRegularExpression>
#include <QString>
#include <QStringList>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

// Partages réseau et téléphones (ADR 0059), sans KDE : la commande `gio` de GLib pilote gvfs,
// qui expose chaque emplacement monté comme un dossier local (/run/user/UID/gvfs/…).
// Analyseurs testés dans tests/tst_files.cpp.
namespace gvfs {

// Schémas affichés : téléphones (mtp, gphoto2, afc) et réseau.
inline QString kindOf(const QString &uri)
{
    const QString scheme = QUrl(uri).scheme();
    if (scheme == QLatin1String("mtp") || scheme == QLatin1String("gphoto2") || scheme == QLatin1String("afc"))
        return QStringLiteral("phone");
    static const QStringList net{QStringLiteral("smb"), QStringLiteral("sftp"), QStringLiteral("ftp"), QStringLiteral("ftps"),
                                 QStringLiteral("dav"), QStringLiteral("davs"), QStringLiteral("nfs"), QStringLiteral("afp")};
    return net.contains(scheme) ? QStringLiteral("network") : QString();
}

// « gio mount -l » :
//   Volume(0): Galaxy A52 -> mtp://SAMSUNG_Android_R58N/
//   Mount(0): partage sur nas -> smb://nas.local/partage/
// → [{ name, uri, kind, mounted }] : un volume déjà monté n'apparaît qu'une fois (mounted = true).
inline QVariantList parseMountList(const QString &out)
{
    static const QRegularExpression re(QStringLiteral("^\\s*(Volume|Mount)\\(\\d+\\):\\s*(.*?)\\s*->\\s*(\\S+)\\s*$"));
    QVariantList list;
    auto indexOf = [&list](const QString &uri) {
        for (int i = 0; i < list.size(); ++i)
            if (list.at(i).toMap().value(QStringLiteral("uri")).toString() == uri)
                return i;
        return -1;
    };
    for (const QString &line : out.split(QLatin1Char('\n'))) {
        const auto m = re.match(line);
        if (!m.hasMatch())
            continue;
        const QString uri = m.captured(3);
        const QString kind = kindOf(uri);
        if (kind.isEmpty())
            continue;
        const bool mounted = m.captured(1) == QLatin1String("Mount");
        const int i = indexOf(uri);
        if (i >= 0) {
            if (mounted) {
                QVariantMap e = list.at(i).toMap();
                e.insert(QStringLiteral("mounted"), true);
                list[i] = e;
            }
            continue;
        }
        list.append(QVariantMap{{QStringLiteral("name"), m.captured(2)}, {QStringLiteral("uri"), uri},
                                {QStringLiteral("kind"), kind}, {QStringLiteral("mounted"), mounted}});
    }
    return list;
}

// « gio list -u -a standard::display-name,standard::target-uri network:/// » : une ligne par machine
// « network:///dnssd-…\t0\t(mountable)\tstandard::display-name=NAS standard::target-uri=smb://nas.local/ »
// → [{ name, uri }] (adresse à monter), sans doublon.
inline QVariantList parseNetworkList(const QString &out)
{
    static const QRegularExpression name(QStringLiteral("standard::display-name=(.*?)(?=\\s+standard::|$)"));
    static const QRegularExpression target(QStringLiteral("standard::target-uri=(\\S+)"));
    QVariantList list;
    QStringList seen;
    for (const QString &line : out.split(QLatin1Char('\n'))) {
        const QString uri = target.match(line).captured(1);
        if (uri.isEmpty() || kindOf(uri) != QLatin1String("network") || seen.contains(uri))
            continue;
        seen << uri;
        QString n = name.match(line).captured(1).trimmed();
        list.append(QVariantMap{{QStringLiteral("name"), n.isEmpty() ? QUrl(uri).host() : n}, {QStringLiteral("uri"), uri}});
    }
    return list;
}

// « gio info URI » : ligne « local path: /run/user/1000/gvfs/smb-share:server=nas,share=partage ».
inline QString parseLocalPath(const QString &out)
{
    static const QRegularExpression re(QStringLiteral("^local path:\\s*(.+)$"), QRegularExpression::MultilineOption);
    return re.match(out).captured(1).trimmed();
}

// Adresse tapée par l'utilisateur → URI gio : « nas.local/partage » → « smb://nas.local/partage »,
// « \\nas\partage » (Windows) → « smb://nas/partage » ; l'utilisateur est ajouté s'il est donné.
inline QString normalizeAddress(const QString &text, const QString &user = {})
{
    QString t = text.trimmed();
    if (t.startsWith(QLatin1String("\\\\")))
        t = QStringLiteral("smb://") + t.mid(2).replace(QLatin1Char('\\'), QLatin1Char('/'));
    if (!t.contains(QLatin1String("://")))
        t = QStringLiteral("smb://") + t;
    QUrl u(t);
    if (!u.isValid() || u.host().isEmpty() || kindOf(u.toString()).isEmpty())
        return {};
    if (!user.trimmed().isEmpty())
        u.setUserName(user.trimmed());
    return u.toString();
}

// Réponses envoyées à « gio mount » (qui pose ses questions sur l'entrée standard) :
// smb : domaine puis mot de passe ; les autres : mot de passe seul (l'utilisateur est dans l'URI).
inline QByteArray mountAnswers(const QString &uri, const QString &password, const QString &domain)
{
    QString s;
    if (QUrl(uri).scheme() == QLatin1String("smb"))
        s += (domain.isEmpty() ? QStringLiteral("WORKGROUP") : domain) + QLatin1Char('\n');
    s += password + QLatin1Char('\n');
    return s.toUtf8();
}

} // namespace gvfs
