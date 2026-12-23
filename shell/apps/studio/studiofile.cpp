#include "studiofile.h"

#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QSaveFile>
#include <QStandardPaths>

namespace {
constexpr qint64 maxSize = 2 * 1024 * 1024;   // un écran QML fait quelques Ko

bool readFile(const QString &path, QString *text, QString *error)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        *error = f.errorString();
        return false;
    }
    if (f.size() > maxSize) {
        *error = QCoreApplication::translate("StudioFile", "Fichier trop gros pour un écran QML.");
        return false;
    }
    *text = QString::fromUtf8(f.readAll());
    return true;
}
}

StudioFile::StudioFile(QObject *parent) : QObject(parent)
{
    // Les éditeurs remplacent souvent le fichier (écrire à côté puis renommer) : le suivi du fichier est
    // alors perdu. On suit aussi le dossier, et on attend que l'écriture se calme.
    m_settle.setSingleShot(true);
    m_settle.setInterval(120);
    connect(&m_settle, &QTimer::timeout, this, &StudioFile::check);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_settle, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
}

QStringList StudioFile::icons() const
{
    QStringList out;
    const auto files = QDir(QStringLiteral(":/qt/qml/Vinx/Controls/icons")).entryList({QStringLiteral("*.svg")}, QDir::Files, QDir::Name);
    for (const QString &f : files)
        out << f.chopped(4);
    return out;
}

bool StudioFile::open(const QUrl &file)
{
    const QString path = file.toLocalFile();
    QString text;
    m_error.clear();
    const bool ok = readFile(path, &text, &m_error);
    if (ok) {
        m_text = text;
        follow(path);
    }
    Q_EMIT pathChanged();
    return ok;
}

bool StudioFile::save(const QUrl &file, const QString &text)
{
    const QString path = file.toLocalFile();
    m_error.clear();
    QSaveFile f(path);
    const QByteArray data = text.toUtf8();
    if (!f.open(QIODevice::WriteOnly) || f.write(data) != data.size() || !f.commit())
        m_error = f.errorString();
    else {
        m_text = text;
        follow(path);
    }
    Q_EMIT pathChanged();
    return m_error.isEmpty();
}

bool StudioFile::changedOnDisk() const
{
    QString text, error;
    return !m_path.isEmpty() && readFile(m_path, &text, &error) && text != m_text;
}

void StudioFile::close()
{
    follow(QString());
    m_text.clear();
    m_error.clear();
    Q_EMIT pathChanged();
}

QUrl StudioFile::folder() const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + QStringLiteral("/VinX Studio");
    QDir().mkpath(dir);
    return QUrl::fromLocalFile(dir);
}

void StudioFile::follow(const QString &path)
{
    if (!m_watcher.files().isEmpty())
        m_watcher.removePaths(m_watcher.files());
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    m_path = path;
    if (!path.isEmpty())
        m_watcher.addPaths({path, QFileInfo(path).absolutePath()});
}

void StudioFile::check()
{
    if (m_path.isEmpty())
        return;
    if (!m_watcher.files().contains(m_path) && QFileInfo::exists(m_path))
        m_watcher.addPath(m_path);
    QString text, error;
    if (!readFile(m_path, &text, &error) || text == m_text)
        return;   // supprimé, illisible ou écrit par le Studio : rien à recharger
    m_text = text;
    Q_EMIT changedElsewhere();
}

void StudioFile::copy(const QString &text) const { QGuiApplication::clipboard()->setText(text); }
QString StudioFile::clipboard() const { return QGuiApplication::clipboard()->text(); }

QVariantList StudioFile::compile(const QString &text)
{
    QVariantList out;
    QQmlEngine *engine = qmlEngine(this);
    if (!engine)
        return out;
    QQmlComponent component(engine);
    component.setData(text.toUtf8(), QUrl(QStringLiteral("qrc:/studio/document.qml")));
    const auto errors = component.errors();
    for (const QQmlError &e : errors)
        out << QVariantMap{{QStringLiteral("line"), e.line()}, {QStringLiteral("message"), e.description()}};
    return out;
}
