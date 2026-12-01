#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Paramètres → Clavier → Raccourcis (ADR 0060) : liste, modification, conflits, raccourcis perso.
class Shortcuts : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    explicit Shortcuts(QObject *parent = nullptr) : QObject(parent) {}
    int revision() const { return m_revision; }

    // [{ id, section, label, keys, defaultKeys, custom, command }]
    Q_INVOKABLE QVariantList list() const;
    Q_INVOKABLE QString fromKey(int key, int modifiers) const;
    // Libellé de l'action qui utilise déjà ces touches (hors « id »), ou "".
    Q_INVOKABLE QString conflict(const QString &id, const QString &keys) const;
    Q_INVOKABLE void set(const QString &id, const QString &keys);
    Q_INVOKABLE void reset(const QString &id);
    Q_INVOKABLE void resetAll();
    // Raccourci personnel qui lance une commande (application : son nom de commande).
    Q_INVOKABLE QString addCustom(const QString &name, const QString &command, const QString &keys);
    Q_INVOKABLE void removeCustom(const QString &id);

Q_SIGNALS:
    void changed();

private:
    int m_revision = 0;
    void apply(const QString &component, const QString &action, const QString &label, const QString &keys) const;
    void bump() { ++m_revision; Q_EMIT changed(); }
};
