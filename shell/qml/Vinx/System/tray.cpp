#include "tray.h"
#include "traypixmap.h"
#include "traywatcher.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QDateTime>
#include <QFile>
#include <QRegularExpression>
#include <QUrl>

namespace {
const QString kWatcher = QStringLiteral("org.kde.StatusNotifierWatcher");
const QString kWatcherPath = QStringLiteral("/StatusNotifierWatcher");
const QString kItem = QStringLiteral("org.kde.StatusNotifierItem");
const QString kMenu = QStringLiteral("com.canonical.dbusmenu");

using traypixmap::Pixmap;

QList<Pixmap> readPixmaps(const QVariant &v)
{
    QList<Pixmap> out;
    if (!v.canConvert<QDBusArgument>())
        return out;
    const QDBusArgument arg = v.value<QDBusArgument>();
    arg.beginArray();
    while (!arg.atEnd()) {
        Pixmap p;
        arg.beginStructure();
        arg >> p.width >> p.height >> p.data;
        arg.endStructure();
        out.append(p);
    }
    arg.endArray();
    return out;
}

// Info-bulle (sa(iiay)ss) : titre et texte.
QString readToolTip(const QVariant &v)
{
    if (!v.canConvert<QDBusArgument>())
        return {};
    const QDBusArgument arg = v.value<QDBusArgument>();
    QString icon, title, text;
    arg.beginStructure();
    arg >> icon;
    arg.beginArray();
    while (!arg.atEnd()) {
        Pixmap p;
        arg.beginStructure();
        arg >> p.width >> p.height >> p.data;
        arg.endStructure();
    }
    arg.endArray();
    arg >> title >> text;
    arg.endStructure();
    return text.isEmpty() ? title : title + QStringLiteral(" — ") + text;
}

// Nœud dbusmenu (ia{sv}av) : enfants directs seulement (sous-menus aplatis d'un niveau, simple).
void readChildren(const QDBusArgument &arg, QVariantList &out, int depth)
{
    int id = 0;
    QVariantMap props;
    arg.beginStructure();
    arg >> id >> props;
    arg.beginArray();
    QList<QDBusVariant> kids;
    while (!arg.atEnd()) {
        QDBusVariant child;
        arg >> child;
        kids.append(child);
    }
    arg.endArray();
    arg.endStructure();
    if (depth > 0) {
        if (!props.value(QStringLiteral("visible"), true).toBool())
            return;
        const bool sep = props.value(QStringLiteral("type")).toString() == QLatin1String("separator");
        QString label = props.value(QStringLiteral("label")).toString();
        label.remove(QRegularExpression(QStringLiteral("_(?=[^_])")));   // accélérateur « _Fichier »
        out.append(QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("text"), label}, {QStringLiteral("separator"), sep},
                               {QStringLiteral("enabled"), props.value(QStringLiteral("enabled"), true).toBool()},
                               {QStringLiteral("checkable"), !props.value(QStringLiteral("toggle-type")).toString().isEmpty()},
                               {QStringLiteral("checked"), props.value(QStringLiteral("toggle-state")).toInt() == 1}});
        return;   // premier niveau seulement
    }
    for (const QDBusVariant &c : std::as_const(kids))
        readChildren(c.variant().value<QDBusArgument>(), out, depth + 1);
}
} // namespace

Tray *Tray::instance()
{
    static Tray *tray = new Tray(QCoreApplication::instance());
    return tray;
}

Tray::Tray(QObject *parent)
    : QObject(parent)
{
    if (qEnvironmentVariableIntValue("VINX_SHELL_PROCESS") != 1)
        return;
    auto bus = QDBusConnection::sessionBus();
    // Recensement par VinX (ADR 0058) si personne ne le fait déjà (module kded désactivé en session VinX).
    if (bus.interface() && !bus.interface()->isServiceRegistered(kWatcher)) {
        auto *own = new TrayWatcher(this);
        if (own->publish()) {
            // Signaux de notre propre recensement : reliés directement, sans passer par le bus.
            connect(own, &TrayWatcher::StatusNotifierItemRegistered, this, &Tray::itemRegistered);
            connect(own, &TrayWatcher::StatusNotifierItemUnregistered, this, &Tray::itemUnregistered);
            m_watcher = own;
        } else {
            delete own;
        }
    }
    m_hostName = QStringLiteral("org.kde.StatusNotifierHost-%1").arg(QCoreApplication::applicationPid());
    bus.registerService(m_hostName);
    bus.connect(kWatcher, kWatcherPath, kWatcher, QStringLiteral("StatusNotifierItemRegistered"), this, SLOT(itemRegistered(QString)));
    bus.connect(kWatcher, kWatcherPath, kWatcher, QStringLiteral("StatusNotifierItemUnregistered"), this, SLOT(itemUnregistered(QString)));
    // Le service de recensement (kded) peut démarrer après le shell, ou redémarrer.
    auto *w = new QDBusServiceWatcher(kWatcher, bus, QDBusServiceWatcher::WatchForRegistration, this);
    connect(w, &QDBusServiceWatcher::serviceRegistered, this, &Tray::watcherAppeared);
    watcherAppeared();
}

void Tray::watcherAppeared()
{
    if (m_watcher) {
        for (const QString &item : m_watcher->registeredItems())
            load(item);
        return;
    }
    auto bus = QDBusConnection::sessionBus();
    if (!bus.interface() || !bus.interface()->isServiceRegistered(kWatcher))
        return;
    registerHost();
    QDBusMessage get = QDBusMessage::createMethodCall(kWatcher, kWatcherPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    get.setArguments({kWatcher, QStringLiteral("RegisteredStatusNotifierItems")});
    const QDBusReply<QDBusVariant> reply = bus.call(get, QDBus::Block, 2000);
    if (reply.isValid())
        for (const QString &item : reply.value().variant().toStringList())
            load(item);
}

void Tray::registerHost()
{
    QDBusMessage msg = QDBusMessage::createMethodCall(kWatcher, kWatcherPath, kWatcher, QStringLiteral("RegisterStatusNotifierHost"));
    msg.setArguments({m_hostName});
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

void Tray::itemRegistered(const QString &item) { load(item); }

void Tray::itemUnregistered(const QString &item)
{
    const auto [service, path] = traypixmap::splitItem(item);
    const QString key = service + path;
    m_items.remove(key);
    m_pixmaps.remove(key);
    m_order.removeAll(key);
    Q_EMIT itemsChanged();
}

// Signal NewIcon, NewStatus, NewTitle… d'un élément : on le relit.
void Tray::itemChanged()
{
    const QString service = message().service();
    const QString path = message().path();
    for (const QString &key : std::as_const(m_order))
        if (m_items.value(key).value(QStringLiteral("service")).toString() == service
            && m_items.value(key).value(QStringLiteral("path")).toString() == path) {
            load(service + path);
            return;
        }
}

void Tray::load(const QString &item)
{
    const auto [service, path] = traypixmap::splitItem(item);
    const QString key = service + path;
    auto bus = QDBusConnection::sessionBus();
    QDBusMessage get = QDBusMessage::createMethodCall(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
    get.setArguments({kItem});
    const QDBusReply<QVariantMap> reply = bus.call(get, QDBus::Block, 2000);
    if (!reply.isValid())
        return;
    const QVariantMap p = reply.value();
    const bool known = m_items.contains(key);
    QVariantMap e;
    e[QStringLiteral("key")] = key;
    e[QStringLiteral("service")] = service;
    e[QStringLiteral("path")] = path;
    e[QStringLiteral("id")] = p.value(QStringLiteral("Id"));
    e[QStringLiteral("title")] = p.value(QStringLiteral("Title"));
    e[QStringLiteral("status")] = p.value(QStringLiteral("Status")).toString();
    e[QStringLiteral("tooltip")] = readToolTip(p.value(QStringLiteral("ToolTip")));
    e[QStringLiteral("hasMenu")] = !p.value(QStringLiteral("Menu")).value<QDBusObjectPath>().path().isEmpty();
    e[QStringLiteral("menuPath")] = p.value(QStringLiteral("Menu")).value<QDBusObjectPath>().path();
    e[QStringLiteral("itemIsMenu")] = p.value(QStringLiteral("ItemIsMenu")).toBool();
    const bool attention = e[QStringLiteral("status")].toString() == QLatin1String("NeedsAttention");
    QString iconName = p.value(attention ? QStringLiteral("AttentionIconName") : QStringLiteral("IconName")).toString();
    if (iconName.isEmpty())
        iconName = p.value(QStringLiteral("IconName")).toString();
    const QImage img = traypixmap::toImage(readPixmaps(p.value(attention ? QStringLiteral("AttentionIconPixmap") : QStringLiteral("IconPixmap"))), 44);
    if (!img.isNull())
        m_pixmaps.insert(key, img);
    // Icône nommée : thème du système (dossier propre à l'application en premier, s'il est donné).
    const QString themePath = p.value(QStringLiteral("IconThemePath")).toString();
    if (!iconName.isEmpty() && !themePath.isEmpty()) {
        for (const char *sub : {"", "/hicolor/scalable/apps", "/hicolor/48x48/apps", "/hicolor/32x32/apps", "/hicolor/22x22/apps"})
            for (const char *ext : {".svg", ".png"}) {
                const QString f = themePath + QLatin1String(sub) + QLatin1Char('/') + iconName + QLatin1String(ext);
                if (QFile::exists(f)) {
                    e[QStringLiteral("iconFile")] = QUrl::fromLocalFile(f).toString();
                    break;
                }
            }
    }
    e[QStringLiteral("iconName")] = iconName;
    e[QStringLiteral("revision")] = ++m_revision;
    m_items.insert(key, e);
    if (!known) {
        m_order.append(key);
        for (const char *sig : {"NewIcon", "NewAttentionIcon", "NewStatus", "NewTitle", "NewToolTip"})
            bus.connect(service, path, kItem, QString::fromLatin1(sig), this, SLOT(itemChanged()));
    }
    Q_EMIT itemsChanged();
}

QVariantList Tray::items() const
{
    QVariantList out;
    for (const QString &key : m_order) {
        QVariantMap e = m_items.value(key);
        if (e.value(QStringLiteral("status")).toString() == QLatin1String("Passive"))
            continue;
        // Source de l'icône : fichier de l'application, sinon pixels fournis, sinon thème.
        QString source = e.value(QStringLiteral("iconFile")).toString();
        if (source.isEmpty() && m_pixmaps.contains(key))
            source = QStringLiteral("image://tray/") + QString::fromLatin1(key.toUtf8().toBase64(QByteArray::Base64UrlEncoding))
                     + QLatin1Char('?') + QString::number(e.value(QStringLiteral("revision")).toInt());
        if (source.isEmpty() && !e.value(QStringLiteral("iconName")).toString().isEmpty())
            source = QStringLiteral("image://theme/") + e.value(QStringLiteral("iconName")).toString();
        e[QStringLiteral("iconSource")] = source;
        out.append(e);
    }
    return out;
}

void Tray::activate(const QString &key, int x, int y)
{
    const QVariantMap e = m_items.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(e.value(QStringLiteral("service")).toString(), e.value(QStringLiteral("path")).toString(),
                                                      kItem, QStringLiteral("Activate"));
    msg.setArguments({x, y});
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

void Tray::secondaryActivate(const QString &key, int x, int y)
{
    const QVariantMap e = m_items.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(e.value(QStringLiteral("service")).toString(), e.value(QStringLiteral("path")).toString(),
                                                      kItem, QStringLiteral("SecondaryActivate"));
    msg.setArguments({x, y});
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

QVariantList Tray::menu(const QString &key)
{
    const QVariantMap e = m_items.value(key);
    const QString service = e.value(QStringLiteral("service")).toString();
    const QString path = e.value(QStringLiteral("menuPath")).toString();
    if (path.isEmpty())
        return {};
    auto bus = QDBusConnection::sessionBus();
    QDBusMessage about = QDBusMessage::createMethodCall(service, path, kMenu, QStringLiteral("AboutToShow"));
    about.setArguments({0});
    bus.call(about, QDBus::Block, 1000);
    QDBusMessage msg = QDBusMessage::createMethodCall(service, path, kMenu, QStringLiteral("GetLayout"));
    msg.setArguments({0, -1, QStringList{QStringLiteral("type"), QStringLiteral("label"), QStringLiteral("enabled"), QStringLiteral("visible"),
                                         QStringLiteral("toggle-type"), QStringLiteral("toggle-state")}});
    const QDBusMessage reply = bus.call(msg, QDBus::Block, 2000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().size() < 2)
        return {};
    QVariantList out;
    readChildren(reply.arguments().at(1).value<QDBusArgument>(), out, 0);
    return out;
}

void Tray::triggerMenu(const QString &key, int id)
{
    const QVariantMap e = m_items.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(e.value(QStringLiteral("service")).toString(), e.value(QStringLiteral("menuPath")).toString(),
                                                      kMenu, QStringLiteral("Event"));
    msg.setArguments({id, QStringLiteral("clicked"), QVariant::fromValue(QDBusVariant(QString())), uint(QDateTime::currentSecsSinceEpoch())});
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

QImage TrayImageProvider::requestImage(const QString &id, QSize *size, const QSize &requested)
{
    const QString key = QString::fromUtf8(QByteArray::fromBase64(id.section(QLatin1Char('?'), 0, 0).toLatin1(), QByteArray::Base64UrlEncoding));
    QImage img = Tray::instance()->pixmap(key);
    if (!img.isNull() && requested.isValid())
        img = img.scaled(requested, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (size)
        *size = img.size();
    return img;
}
