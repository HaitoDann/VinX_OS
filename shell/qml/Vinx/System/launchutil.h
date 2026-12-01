#pragma once

#include <QString>
#include <QStringList>

// Lance une application détachée, sans lui transmettre les variables propres au processus du bureau
// (VINX_SHELL_PROCESS) : sinon Fichiers, Paramètres… lancés depuis le dock se croyaient le bureau.
// L'application est ensuite placée dans son propre scope systemd (app-vinx-<programme>-<aléa>.scope,
// comme Plasma) : sans cela elle restait dans le groupe de vinx-shell.service et le redémarrage du
// bureau (mise à jour, plantage) la fermait.
bool vinxStartDetached(const QString &program, const QStringList &arguments);

// Nom du scope systemd d'une application : « app-vinx-<programme>-<suffixe>.scope », les caractères
// interdits dans un nom d'unité remplacés par « _ ». Exposé pour les tests.
QString vinxScopeName(const QString &program, const QString &suffix);
