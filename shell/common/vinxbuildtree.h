#pragma once
#include <QCoreApplication>
#include <QDir>
#include <QString>

// Modules QML du dossier de compilation : seulement pour un programme lancé depuis ce dossier
// (développement, tests). Un programme installé (/usr/bin) ne doit jamais les charger : sur le
// portable, vinx-dev laisse le dossier en place et Qt 6.8 refusait alors de démarrer
// (« Vinx.Shell is ambiguous », Paramètres ne s'ouvrait plus, 17/12/2026).
inline bool vinxRunsFromBuildTree()
{
    const QString qml = QDir::cleanPath(QStringLiteral(VINX_BUILD_QML_DIR));
    const QString root = QDir::cleanPath(qml + QStringLiteral("/.."));
    return QDir(qml).exists() && QDir::cleanPath(QCoreApplication::applicationDirPath()).startsWith(root + QLatin1Char('/'));
}
