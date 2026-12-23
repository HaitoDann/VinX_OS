#include "userwidgets.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

namespace {
constexpr int maxWidgets = 20;
constexpr qint64 maxSize = 256 * 1024;   // au-delà, le fichier n'est même pas lu
constexpr int maxCrashes = 2;            // avant le bureau de secours, au 5e arrêt (ADR 0049)

bool validName(const QString &name)
{
    static const QRegularExpression re(QStringLiteral("\\A[a-z0-9]+(-[a-z0-9]+)*\\z"));
    return name.size() <= 40 && re.match(name).hasMatch();
}
}

UserWidgets::UserWidgets(QObject *parent) : QObject(parent)
{
    m_dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/vinx/widgets");
    QString state = qEnvironmentVariable("XDG_STATE_HOME");
    if (state.isEmpty())
        state = QDir::homePath() + QStringLiteral("/.local/state");
    m_marker = state + QStringLiteral("/vinx/widgets-chargement");
    QDir().mkpath(m_dir);

    m_settle.setSingleShot(true);
    m_settle.setInterval(120);
    connect(&m_settle, &QTimer::timeout, this, &UserWidgets::reload);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_settle, qOverload<>(&QTimer::start));
    m_healthy.setSingleShot(true);
    m_healthy.setInterval(10000);
    connect(&m_healthy, &QTimer::timeout, this, [this] { QFile::remove(m_marker); });
    reload();
}

QString UserWidgets::file(const QString &name) const { return m_dir + QLatin1Char('/') + name + QStringLiteral(".qml"); }

void UserWidgets::reload()
{
    QVariantList items;
    QStringList paths{m_dir};
    const auto entries = QDir(m_dir).entryInfoList({QStringLiteral("*.qml")}, QDir::Files | QDir::Readable, QDir::Name);
    for (const QFileInfo &info : entries) {
        const QString name = info.completeBaseName();
        QFile f(info.filePath());
        if (items.size() >= maxWidgets || !validName(name) || info.size() > maxSize || !f.open(QIODevice::ReadOnly))
            continue;
        const QString text = QString::fromUtf8(f.readAll());
        // Titre : l'identifiant écrit dans le widget (accents compris) quand il correspond au fichier.
        static const QRegularExpression key(QStringLiteral("^\\s*key:\\s*\"([^\"\\\\]*)\""), QRegularExpression::MultilineOption);
        QString title = key.match(text).captured(1).trimmed();
        if (title.isEmpty() || nameFor(title) != name)
            title = name;
        title.replace(QLatin1Char('-'), QLatin1Char(' '));
        title[0] = title.at(0).toUpper();
        items << QVariantMap{{QStringLiteral("name"), name}, {QStringLiteral("title"), title},
                             {QStringLiteral("path"), info.filePath()}, {QStringLiteral("text"), text}};
        paths << info.filePath();
    }
    // Un fichier remplacé n'est plus suivi, et le dossier a pu être recréé.
    QDir().mkpath(m_dir);
    const QStringList followed = m_watcher.files() + m_watcher.directories();
    for (const QString &p : std::as_const(paths))
        if (!followed.contains(p))
            m_watcher.addPath(p);
    if (items == m_items)
        return;
    m_items = items;
    Q_EMIT itemsChanged();
}

QString UserWidgets::nameFor(const QString &identifier)
{
    static const QRegularExpression marks(QStringLiteral("\\p{Mn}")), other(QStringLiteral("[^a-z0-9]+")), ends(QStringLiteral("^-|-$"));
    QString s = identifier.normalized(QString::NormalizationForm_D).toLower();
    s.remove(marks);
    s.replace(other, QStringLiteral("-"));
    s = s.left(40);
    s.remove(ends);
    return s;
}

bool UserWidgets::exists(const QString &name) const { return validName(name) && QFileInfo::exists(file(name)); }

bool UserWidgets::install(const QString &name, const QString &text)
{
    if (!validName(name) || (!exists(name) && m_items.size() >= maxWidgets))
        return false;
    QDir().mkpath(m_dir);
    QSaveFile f(file(name));
    const QByteArray data = text.toUtf8();
    if (!f.open(QIODevice::WriteOnly) || f.write(data) != data.size() || !f.commit())
        return false;
    reload();
    return true;
}

bool UserWidgets::remove(const QString &name)
{
    if (!exists(name) || !QFile::moveToTrash(file(name)))
        return false;
    reload();
    return true;
}

bool UserWidgets::guard()
{
    // Un aperçu (--demo, --screenshot) se ferme vite : ce n'est pas un arrêt du bureau.
    if (qEnvironmentVariableIntValue("VINX_SHELL_PROCESS") != 1)
        return true;
    if (!m_healthy.isActive()) {
        int crashes = 0;
        QFile f(m_marker);
        if (f.open(QIODevice::ReadOnly)) {
            crashes = f.readAll().trimmed().toInt();
            f.close();
        }
        if (crashes >= maxCrashes) {
            QFile::remove(m_marker);
            return false;
        }
        QDir().mkpath(QFileInfo(m_marker).absolutePath());
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
            f.write(QByteArray::number(crashes + 1));
    }
    m_healthy.start();
    return true;
}
