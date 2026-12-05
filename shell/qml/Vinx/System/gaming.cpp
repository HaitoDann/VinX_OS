#include "gaming.h"
#include "gamingparse.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>

#include <fcntl.h>
#include <linux/joystick.h>
#include <sys/ioctl.h>
#include <unistd.h>

static QString readText(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()).trimmed() : QString();
}

Gaming::Gaming(QObject *parent)
    : QObject(parent)
{
    // Branchement ou débranchement : /dev/input change ; batterie : relue toutes les 30 s.
    if (QFileInfo::exists(QStringLiteral("/dev/input")))
        m_watch.addPath(QStringLiteral("/dev/input"));
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, this, [this] { QTimer::singleShot(800, this, &Gaming::refresh); });
    m_poll.setInterval(30000);
    connect(&m_poll, &QTimer::timeout, this, &Gaming::refresh);
    m_poll.start();
    refresh();
}

void Gaming::refresh()
{
    QVariantList pads;
    // Batteries des appareils (manettes, souris…) : power_supply « scope=Device ».
    QList<QPair<QString, QString>> batteries;   // (chemin réel de l'appareil, dossier power_supply)
    const QDir ps(QStringLiteral("/sys/class/power_supply"));
    for (const QString &n : ps.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString d = ps.filePath(n);
        if (readText(d + QStringLiteral("/scope")) == QLatin1String("Device"))
            batteries.append({QFileInfo(d + QStringLiteral("/device")).canonicalFilePath(), d});
    }
    const QDir input(QStringLiteral("/sys/class/input"));
    for (const QString &n : input.entryList({QStringLiteral("js*")}, QDir::Dirs | QDir::System)) {
        const QString dev = input.filePath(n) + QStringLiteral("/device");
        const QString real = QFileInfo(dev).canonicalFilePath();
        bool ok = false;
        const quint16 vendor = readText(dev + QStringLiteral("/id/vendor")).toUShort(&ok, 16);
        int battery = -1;
        bool charging = false;
        for (const auto &b : batteries) {
            if (!b.first.isEmpty() && real.startsWith(b.first)) {
                const QString cap = readText(b.second + QStringLiteral("/capacity"));
                battery = cap.isEmpty() ? -1 : cap.toInt();
                charging = readText(b.second + QStringLiteral("/status")) == QLatin1String("Charging");
                break;
            }
        }
        const quint16 bus = readText(dev + QStringLiteral("/id/bustype")).toUShort(nullptr, 16);
        pads.append(QVariantMap{{QStringLiteral("name"), readText(dev + QStringLiteral("/name"))},
                                {QStringLiteral("path"), QStringLiteral("/dev/input/") + n},
                                {QStringLiteral("vendor"), vendor},
                                {QStringLiteral("layout"), gaming::layoutFor(vendor)},
                                {QStringLiteral("battery"), battery},
                                {QStringLiteral("charging"), charging},
                                {QStringLiteral("bus"), bus == 0x05 ? QStringLiteral("bluetooth") : QStringLiteral("usb")}});
    }
    if (pads != m_pads) {
        m_pads = pads;
        Q_EMIT gamepadsChanged();
    }
}

QVariantList Gaming::buttons(const QString &path) const
{
    QVariantList out;
    QString layout = QStringLiteral("generic");
    for (const QVariant &p : m_pads)
        if (p.toMap().value(QStringLiteral("path")).toString() == path)
            layout = p.toMap().value(QStringLiteral("layout")).toString();
    const int fd = ::open(QFile::encodeName(path).constData(), O_RDONLY | O_NONBLOCK);
    if (fd < 0)
        return out;
    char count = 0;
    __u16 map[KEY_MAX - BTN_MISC + 1] = {};
    if (::ioctl(fd, JSIOCGBUTTONS, &count) >= 0 && ::ioctl(fd, JSIOCGBTNMAP, map) >= 0)
        for (int i = 0; i < count; ++i)
            out.append(QVariantMap{{QStringLiteral("index"), i}, {QStringLiteral("label"), gaming::buttonLabel(map[i], layout)}});
    ::close(fd);
    return out;
}

bool Gaming::startTest(const QString &path)
{
    stopTest();
    m_fd = ::open(QFile::encodeName(path).constData(), O_RDONLY | O_NONBLOCK);
    if (m_fd < 0)
        return false;
    m_notifier = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, &Gaming::readEvents);
    m_testPath = path;
    Q_EMIT testingChanged();
    return true;
}

void Gaming::stopTest()
{
    delete m_notifier;
    m_notifier = nullptr;
    if (m_fd >= 0)
        ::close(m_fd);
    m_fd = -1;
    if (!m_testPath.isEmpty()) {
        m_testPath.clear();
        Q_EMIT testingChanged();
    }
}

void Gaming::readEvents()
{
    js_event e;
    while (::read(m_fd, &e, sizeof e) == sizeof e) {
        if (e.type & JS_EVENT_INIT)
            continue;
        if (e.type == JS_EVENT_BUTTON)
            Q_EMIT buttonChanged(e.number, e.value != 0);
        else if (e.type == JS_EVENT_AXIS)
            Q_EMIT axisChanged(e.number, e.value);
    }
}

QVariantMap Gaming::temperatures() const
{
    QVariantMap out{{QStringLiteral("cpu"), -1}, {QStringLiteral("gpu"), -1}};
    const QDir hw(QStringLiteral("/sys/class/hwmon"));
    for (const QString &n : hw.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString kind = gaming::sensorKind(readText(hw.filePath(n) + QStringLiteral("/name")));
        if (kind.isEmpty() || out.value(kind).toInt() >= 0)
            continue;
        const QString t = readText(hw.filePath(n) + QStringLiteral("/temp1_input"));
        if (!t.isEmpty())
            out.insert(kind, qRound(t.toInt() / 1000.0));
    }
    return out;
}

QString Gaming::cover(const QString &exec) const
{
    const int id = gaming::steamAppId(exec);
    if (id <= 0)
        return {};
    const QString home = QDir::homePath();
    for (const QString &root : {home + QStringLiteral("/.local/share/Steam"), home + QStringLiteral("/.steam/steam"),
                                home + QStringLiteral("/.var/app/com.valvesoftware.Steam/.local/share/Steam")}) {
        const QString cache = root + QStringLiteral("/appcache/librarycache/");
        // Ancienne disposition (fichier à plat) et nouvelle (un dossier par jeu).
        for (const QString &f : {cache + QStringLiteral("%1_library_600x900.jpg").arg(id), cache + QStringLiteral("%1/library_600x900.jpg").arg(id)})
            if (QFileInfo::exists(f))
                return QUrl::fromLocalFile(f).toString();
    }
    return {};
}
