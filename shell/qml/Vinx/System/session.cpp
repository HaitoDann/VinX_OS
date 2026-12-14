#include "session.h"
#include "launchutil.h"
#include "accentpick.h"
#include "gtksync.h"

#include <QImageReader>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusInterface>
#include <QDir>
#include <QFile>
#include <QUrl>
#include <algorithm>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSysInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace {
const QString kLogin = QStringLiteral("org.freedesktop.login1");
}

Session::Session(QObject *parent)
    : QObject(parent)
{
    // Verrouillage (kscreenlocker) : l'arrivée sur le bureau est rejouée au déverrouillage (ADR 0061).
    auto bus = QDBusConnection::sessionBus();
    if (bus.isConnected())
        for (const QString &path : {QStringLiteral("/ScreenSaver"), QStringLiteral("/org/freedesktop/ScreenSaver")})
            bus.connect(QString(), path, QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("ActiveChanged"),
                        this, SLOT(onScreenSaverActive(bool)));
}

QString Session::userName() const
{
    return qEnvironmentVariable("USER");
}

QString Session::osName() const
{
    QFile f(QStringLiteral("/etc/os-release"));
    if (f.open(QIODevice::ReadOnly)) {
        for (const QByteArray &line : f.readAll().split('\n')) {
            if (line.startsWith("PRETTY_NAME="))
                return QString::fromUtf8(line.mid(12)).remove(QLatin1Char('"'));
        }
    }
    return QStringLiteral("VinX OS");
}

void Session::callManager(const QString &method)
{
    QDBusInterface m(kLogin, QStringLiteral("/org/freedesktop/login1"), QStringLiteral("org.freedesktop.login1.Manager"),
                     QDBusConnection::systemBus());
    m.asyncCall(method, true);   // true = autorise une demande d'authentification si nécessaire
}

void Session::callSession(const QString &method)
{
    QDBusInterface s(kLogin, QStringLiteral("/org/freedesktop/login1/session/auto"), QStringLiteral("org.freedesktop.login1.Session"),
                     QDBusConnection::systemBus());
    s.asyncCall(method);
}

void Session::lock() { callSession(QStringLiteral("Lock")); }
void Session::logout()
{
    // Session autonome (ADR 0053) : arrêt propre de la cible ; KWin et la session se terminent ensuite.
    if (qEnvironmentVariableIntValue("VINX_STANDALONE") == 1
        && QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("--user"), QStringLiteral("stop"), QStringLiteral("vinx-session.target")}))
        return;
    callSession(QStringLiteral("Terminate"));
}
void Session::suspend() { callManager(QStringLiteral("Suspend")); }
void Session::reboot() { callManager(QStringLiteral("Reboot")); }
void Session::powerOff() { callManager(QStringLiteral("PowerOff")); }

bool Session::launch(const QString &program, const QStringList &arguments)
{
    if (QStandardPaths::findExecutable(program).isEmpty())
        return false;
    return vinxStartDetached(program, arguments);
}

bool Session::firstArrival() const
{
    const QByteArray force = qgetenv("VINX_ARRIVAL");
    if (!force.isEmpty())
        return force == "1";
    if (qEnvironmentVariable("VINX_SESSION") != QLatin1String("1"))
        return false;
    const QString runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (runtime.isEmpty())
        return false;
    QFile mark(runtime + QStringLiteral("/vinx-arrived"));
    if (mark.exists())
        return false;
    mark.open(QIODevice::WriteOnly);
    return true;
}

bool Session::fileExists(const QString &path) const
{
    return !path.isEmpty() && QFile::exists(path);
}

void Session::invokeKWinShortcut(const QString &name)
{
    QDBusInterface kwin(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/component/kwin"),
                        QStringLiteral("org.kde.kglobalaccel.Component"), QDBusConnection::sessionBus());
    kwin.asyncCall(QStringLiteral("invokeShortcut"), name);
}

QVariantList Session::wallpapers() const
{
    QVariantList out;
    const QDir root(QStringLiteral("/usr/share/wallpapers"));
    // Fonds retirés (violets et biseau, ADR 0040) : encore présents sur les systèmes installés
    // avant leur retrait de l'ISO, mais plus proposés.
    static const QStringList retired = {QStringLiteral("VinX"), QStringLiteral("VinX-Minimal"), QStringLiteral("VinX-Biseau")};
    for (const QString &pkg : root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        if (retired.contains(pkg))
            continue;
        const QDir images(root.filePath(pkg + QStringLiteral("/contents/images")));
        // Images classiques d'abord : les SVG des fonds Debian (filtres, images incluses) ne s'affichent
        // pas avec le moteur SVG de Qt ; le SVG ne sert que s'il est seul (fonds dessinés VinX).
        QStringList files = images.entryList({QStringLiteral("*.png"), QStringLiteral("*.jpg"), QStringLiteral("*.jpeg")}, QDir::Files);
        if (files.isEmpty())
            files = images.entryList({QStringLiteral("*.svg")}, QDir::Files);
        if (files.isEmpty())
            continue;
        // Préfère la plus grande définition (noms « LARGEURxHAUTEUR.ext »).
        std::sort(files.begin(), files.end(), [](const QString &a, const QString &b) {
            return a.section(QLatin1Char('x'), 0, 0).toInt() > b.section(QLatin1Char('x'), 0, 0).toInt();
        });
        QString name = pkg;
        QFile meta(root.filePath(pkg + QStringLiteral("/metadata.json")));
        if (meta.open(QIODevice::ReadOnly)) {
            const QString n = QJsonDocument::fromJson(meta.readAll()).object().value(QStringLiteral("KPlugin")).toObject()
                                  .value(QStringLiteral("Name")).toString();
            if (!n.isEmpty())
                name = n;
        }
        const QString preview = root.filePath(pkg + QStringLiteral("/contents/screenshot.png"));
        out.append(QVariantMap{{QStringLiteral("name"), name}, {QStringLiteral("path"), images.filePath(files.first())},
                               {QStringLiteral("preview"), QFile::exists(preview) ? preview : images.filePath(files.last())}});
    }
    // « VinX Logo » est dessiné en direct par le shell : toujours proposé, même sans les images de l'ISO.
    for (const auto &[pkg, label] : {std::pair{QStringLiteral("VinX-Logo-Sombre"), QStringLiteral("VinX Logo sombre")},
                                     std::pair{QStringLiteral("VinX-Logo"), QStringLiteral("VinX Logo")}}) {
        const QString path = QStringLiteral("/usr/share/wallpapers/%1/contents/images/3840x2160.png").arg(pkg);
        const bool present = std::any_of(out.cbegin(), out.cend(), [&](const QVariant &v) { return v.toMap().value(QStringLiteral("path")).toString() == path; });
        if (!present)
            out.prepend(QVariantMap{{QStringLiteral("name"), label}, {QStringLiteral("path"), path}, {QStringLiteral("preview"), QString()}});
    }
    // Images ajoutées par l'utilisateur (« Ajouter une image… »).
    const QDir mine(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/wallpapers"));
    for (const QFileInfo &fi : mine.entryInfoList({QStringLiteral("*.png"), QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.webp")},
                                                  QDir::Files, QDir::Name))
        out.append(QVariantMap{{QStringLiteral("name"), fi.completeBaseName()}, {QStringLiteral("path"), fi.absoluteFilePath()},
                               {QStringLiteral("preview"), fi.absoluteFilePath()}});
    return out;
}

QString Session::addWallpaper(const QUrl &image) const
{
    const QString src = image.isLocalFile() ? image.toLocalFile() : image.toString();
    if (!QFileInfo(src).isFile())
        return {};
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/wallpapers");
    QDir().mkpath(dir);
    const QString dst = dir + QLatin1Char('/') + QFileInfo(src).fileName();
    if (QFileInfo(src).absoluteFilePath() == QFileInfo(dst).absoluteFilePath())
        return dst;
    QFile::remove(dst);
    return QFile::copy(src, dst) ? dst : QString();
}

QString Session::pickAccent(const QString &imagePath, const QVariantList &accents, const QString &neutral) const
{
    QList<accentpick::Candidate> candidates;
    for (const QVariant &v : accents) {
        const QVariantMap m = v.toMap();
        candidates.append({m.value(QStringLiteral("id")).toString(), QColor(m.value(QStringLiteral("fill")).toString())});
    }
    QImageReader reader(imagePath);
    const QSize size = reader.size();
    if (size.isValid())   // décodage réduit quand le format le permet (JPEG)
        reader.setScaledSize(size.scaled(256, 256, Qt::KeepAspectRatio));
    return accentpick::pick(reader.read(), candidates, neutral);
}

QString Session::kernelVersion() const { return QSysInfo::kernelVersion(); }
QString Session::hostName() const { return QSysInfo::machineHostName(); }

QString Session::capture(const QString &program, const QStringList &arguments) const
{
    QProcess p;
    p.start(program, arguments);
    if (!p.waitForFinished(3000) || p.exitStatus() != QProcess::NormalExit || p.exitCode() != 0) {
        p.kill();
        return {};
    }
    return QString::fromUtf8(p.readAllStandardOutput());
}

bool Session::run(const QString &program, const QStringList &arguments) const
{
    QProcess p;
    p.start(program, arguments);
    if (!p.waitForFinished(5000)) {
        p.kill();
        return false;
    }
    return p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
}

void Session::callDBus(const QString &service, const QString &path, const QString &interface,
                       const QString &method, const QVariantList &arguments) const
{
    QDBusMessage msg = QDBusMessage::createMethodCall(service, path, interface, method);
    msg.setArguments(arguments);
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

QString Session::desktopPath() const
{
    return QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
}

QVariantList Session::desktopEntries() const
{
    QVariantList out;
    const QDir dir(desktopPath());
    if (!dir.exists() || dir.absolutePath() == QDir::homePath())
        return out;
    const auto infos = dir.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot, QDir::DirsFirst | QDir::Name | QDir::IgnoreCase);
    for (const QFileInfo &fi : infos)
        out.append(QVariantMap{{QStringLiteral("name"), fi.fileName()}, {QStringLiteral("path"), fi.absoluteFilePath()},
                               {QStringLiteral("isDir"), fi.isDir()}, {QStringLiteral("ext"), fi.suffix().toLower()}});
    return out;
}

QString Session::createInDesktop(const QString &name, bool folder)
{
    QDir dir(desktopPath());
    if (!dir.mkpath(QStringLiteral(".")))
        return {};
    const QFileInfo base(name);
    const QString stem = folder ? name : base.completeBaseName();
    const QString ext = folder || base.suffix().isEmpty() ? QString() : QLatin1Char('.') + base.suffix();
    QString candidate = name;
    for (int n = 2; dir.exists(candidate); ++n)
        candidate = QStringLiteral("%1 (%2)%3").arg(stem).arg(n).arg(ext);
    const QString path = dir.filePath(candidate);
    if (folder)
        return dir.mkdir(candidate) ? path : QString();
    QFile file(path);
    return file.open(QIODevice::WriteOnly | QIODevice::NewOnly) ? path : QString();
}

void Session::syncGtk(bool dark, const QString &accentId, const QString &fill, const QString &ink) const
{
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    for (const char *dir : {"gtk-3.0", "gtk-4.0"}) {
        const QString d = config + QLatin1Char('/') + QLatin1String(dir);
        QDir().mkpath(d);
        QFile ini(d + QStringLiteral("/settings.ini"));
        if (ini.open(QIODevice::WriteOnly | QIODevice::Truncate))
            ini.write(gtksync::settingsIni(dark).toUtf8());
        // gtk.css : seul le bloc de couleurs VinX est remplacé ; le reste (KDE, billes, règles personnelles) reste.
        QFile css(d + QStringLiteral("/gtk.css"));
        const QString existing = css.open(QIODevice::ReadOnly) ? QString::fromUtf8(css.readAll()) : QString();
        css.close();
        const QString merged = gtksync::merge(existing, gtksync::css(fill, ink, dark));
        if (merged != existing && css.open(QIODevice::WriteOnly | QIODevice::Truncate))
            css.write(merged.toUtf8());
    }
    // Firefox : billes VinX dans la barre d'onglets (user.js de chaque profil existant).
    const QString home = QDir::homePath();
    for (const QString &base : {home + QStringLiteral("/.mozilla/firefox"), config + QStringLiteral("/mozilla/firefox")}) {
        const QDir root(base);
        for (const QString &profile : root.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (!QFile::exists(root.filePath(profile + QStringLiteral("/prefs.js"))))
                continue;
            QFile js(root.filePath(profile + QStringLiteral("/user.js")));
            const QString existing = js.open(QIODevice::ReadOnly) ? QString::fromUtf8(js.readAll()) : QString();
            js.close();
            const QString merged = gtksync::mergeFirefox(existing);
            if (merged != existing && js.open(QIODevice::WriteOnly | QIODevice::Truncate))
                js.write(merged.toUtf8());
            const QString chromeDir = root.filePath(profile + QStringLiteral("/chrome"));
            QDir().mkpath(chromeDir);
            QFile css(chromeDir + QStringLiteral("/userChrome.css"));
            const QString oldCss = css.open(QIODevice::ReadOnly) ? QString::fromUtf8(css.readAll()) : QString();
            css.close();
            const QString newCss = gtksync::mergeFirefoxCss(oldCss);
            if (newCss != oldCss && css.open(QIODevice::WriteOnly | QIODevice::Truncate))
                css.write(newCss.toUtf8());
        }
    }
    // libadwaita et portail : thème sombre, accent, police, curseurs (gsettings, si présent).
    const QString iface = QStringLiteral("org.gnome.desktop.interface");
    const QList<QStringList> keys = {
        {QStringLiteral("color-scheme"), dark ? QStringLiteral("prefer-dark") : QStringLiteral("default")},
        {QStringLiteral("accent-color"), gtksync::adwaitaAccent(accentId)},
        {QStringLiteral("font-name"), QStringLiteral("IBM Plex Sans 10")},
        {QStringLiteral("cursor-theme"), QStringLiteral("vinx-cursors")},
        {QStringLiteral("icon-theme"), QStringLiteral("VinX")},
        {QStringLiteral("gtk-theme"), QStringLiteral("Adwaita")}};
    for (const QStringList &kv : keys)
        QProcess::startDetached(QStringLiteral("gsettings"), {QStringLiteral("set"), iface, kv[0], kv[1]});
}

bool Session::playSound(const QString &name) const
{
    static const QRegularExpression valid(QStringLiteral("^[a-z-]+$"));
    if (!valid.match(name).hasMatch())
        return false;
    QString dir = qEnvironmentVariable("VINX_SOUNDS_DIR");
    if (dir.isEmpty())
        dir = QStringLiteral("/usr/share/sounds/vinx");
    const QString file = dir + QLatin1Char('/') + name + QStringLiteral(".wav");
    if (!QFile::exists(file))
        return false;
    if (name == QLatin1String("login")) {
        const QString runtime = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
        QFile mark(runtime + QStringLiteral("/vinx-login-sound"));
        if (runtime.isEmpty() || mark.exists() || !mark.open(QIODevice::WriteOnly))
            return false;
    }
    if (QProcess::startDetached(QStringLiteral("pw-play"), {QStringLiteral("--volume"), QStringLiteral("0.6"), file}))
        return true;
    return QProcess::startDetached(QStringLiteral("paplay"), {file});
}

void Session::inhibitIdle(bool on, const QString &reason)
{
    const QString svc = QStringLiteral("org.freedesktop.ScreenSaver");
    if (on && m_inhibitCookie == 0) {
        QDBusMessage m = QDBusMessage::createMethodCall(svc, QStringLiteral("/ScreenSaver"), svc, QStringLiteral("Inhibit"));
        m << QStringLiteral("vinx-shell") << (reason.isEmpty() ? QStringLiteral("Présentation") : reason);
        const QDBusMessage r = QDBusConnection::sessionBus().call(m, QDBus::Block, 2000);
        if (r.type() == QDBusMessage::ReplyMessage && !r.arguments().isEmpty())
            m_inhibitCookie = r.arguments().constFirst().toUInt();
    } else if (!on && m_inhibitCookie != 0) {
        QDBusMessage m = QDBusMessage::createMethodCall(svc, QStringLiteral("/ScreenSaver"), svc, QStringLiteral("UnInhibit"));
        m << m_inhibitCookie;
        QDBusConnection::sessionBus().call(m, QDBus::NoBlock);
        m_inhibitCookie = 0;
    }
}
