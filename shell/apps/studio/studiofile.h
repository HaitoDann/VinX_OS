#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// VinX Studio (ADR 0084) : fichier ouvert (lecture, enregistrement, suivi des changements faits par
// un autre programme, par exemple Claude Code), presse-papiers et vérification du QML par Qt.
class StudioFile : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QString path READ path NOTIFY pathChanged)
    Q_PROPERTY(QString error READ error NOTIFY pathChanged)
    Q_PROPERTY(QStringList icons READ icons CONSTANT)

public:
    explicit StudioFile(QObject *parent = nullptr);

    QString path() const { return m_path; }
    QString error() const { return m_error; }
    QStringList icons() const;

    // Ouvre et suit le fichier ; en cas d'échec, « error » dit pourquoi et le fichier suivi ne change pas.
    Q_INVOKABLE bool open(const QUrl &file);
    // Enregistre (écriture atomique) puis suit ce fichier.
    Q_INVOKABLE bool save(const QUrl &file, const QString &text);
    // Le fichier a-t-il été changé ailleurs depuis la dernière lecture ou écriture ?
    Q_INVOKABLE bool changedOnDisk() const;
    // Contenu à la dernière lecture ou écriture.
    Q_INVOKABLE QString text() const { return m_text; }
    Q_INVOKABLE void close();
    // Dossier proposé pour les nouveaux fichiers (Documents/VinX Studio), créé au besoin.
    Q_INVOKABLE QUrl folder() const;

    Q_INVOKABLE void copy(const QString &text) const;
    Q_INVOKABLE QString clipboard() const;
    // Erreurs de compilation [{ line, message }]. Compiler n'exécute rien.
    Q_INVOKABLE QVariantList compile(const QString &text);

Q_SIGNALS:
    void pathChanged();
    void changedElsewhere();

private:
    void follow(const QString &path);
    void check();

    QString m_path;
    QString m_error;
    QString m_text;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
};
