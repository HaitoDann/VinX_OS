#pragma once

#include <QProcess>
#include <QProcessEnvironment>
#include <QString>
#include <QStringList>

// Lance une application détachée, sans lui transmettre les variables propres au processus du bureau
// (VINX_SHELL_PROCESS) : sinon Fichiers, Paramètres… lancés depuis le dock se croyaient le bureau.
inline bool vinxStartDetached(const QString &program, const QStringList &arguments)
{
    QProcess p;
    p.setProgram(program);
    p.setArguments(arguments);
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.remove(QStringLiteral("VINX_SHELL_PROCESS"));
    p.setProcessEnvironment(env);
    return p.startDetached();
}
