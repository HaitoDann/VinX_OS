#pragma once

// Démarrage commun des applications VinX (Paramètres, Store, Bienvenue).

#include <QCommandLineParser>
#include "vinxbuildtree.h"
#include "vinxi18n.h"
#include "themeicons.h"
#include "windowshadow.h"
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlError>
#include <QQuickWindow>
#include <QTimer>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDateTime>
#include <QFile>

// Démarrage manqué (lot fiabilité, 17/12/2026) : plus d'échec silencieux. Les erreurs QML vont dans
// ~/.local/state/vinx/echecs/<application>.log (joint par « vinx-dev rapport ») et une bulle prévient.
inline void vinxReportStartFailure(const QString &app, const QStringList &errors)
{
    QString state = qEnvironmentVariable("XDG_STATE_HOME");
    if (state.isEmpty())
        state = QDir::homePath() + QStringLiteral("/.local/state");
    const QString dir = state + QStringLiteral("/vinx/echecs");
    QDir().mkpath(dir);
    QFile log(dir + QLatin1Char('/') + app + QStringLiteral(".log"));
    if (log.open(QIODevice::WriteOnly | QIODevice::Truncate))
        log.write((QDateTime::currentDateTime().toString(Qt::ISODate) + QStringLiteral(" ") + app + QStringLiteral(" ") +
                   QStringLiteral(VINX_VERSION) + QLatin1Char('\n') + errors.join(QLatin1Char('\n')) + QLatin1Char('\n')).toUtf8());
    for (const QString &e : errors)
        fprintf(stderr, "%s\n", qPrintable(e));
    if (QGuiApplication::platformName() == QLatin1String("offscreen"))
        return;
    QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"),
                                                    QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
    m << QStringLiteral("VinX") << 0u << QStringLiteral("dialog-error")
      << QCoreApplication::translate("AppMain", "%1 n'a pas pu démarrer").arg(QGuiApplication::applicationDisplayName())
      << QCoreApplication::translate("AppMain", "L'erreur est enregistrée ; « vinx-dev rapport » la joint au rapport.")
      << QStringList() << QVariantMap() << -1;
    QDBusConnection::sessionBus().call(m, QDBus::Block, 2000);
}

inline int vinxAppMain(int argc, char *argv[], const char *appName, const char *desktopId, const char *qmlUrl,
                       const QList<QCommandLineOption> &extraOptions = {}, const QStringList &stringProperties = {})
{
    QGuiApplication app(argc, argv);
    // Captures hors écran (vinx-dev rapport) : les commandes lancées (kscreen-doctor…) doivent
    // voir le vrai bureau, pas l'écran factice de la plateforme « offscreen ». Seulement pour le rapport
    // (VINX_CAPTURE_LIVE=1) : pendant les tests de construction, il n'y a pas de vrai bureau et
    // kscreen-doctor s'arrêtait brutalement à chaque appel.
    if (QGuiApplication::platformName() == QLatin1String("offscreen") && qEnvironmentVariableIntValue("VINX_CAPTURE_LIVE") == 1)
        qunsetenv("QT_QPA_PLATFORM");
    vinxInstallTranslator(app);
    app.setApplicationName(QString::fromLatin1(appName));
    app.setApplicationVersion(QStringLiteral(VINX_VERSION));
    app.setDesktopFileName(QString::fromLatin1(desktopId));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("vinx-logo")));

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption shot(QStringLiteral("screenshot"), QStringLiteral("Enregistre une capture puis quitte."), QStringLiteral("fichier"));
    parser.addOption(shot);
    for (const auto &o : extraOptions)
        parser.addOption(o);
    vinxAddWindowOptions(parser);
    parser.process(app);

    QQmlApplicationEngine engine;
    // image://theme/<nom> : logos des applications installées (Store, Paramètres…).
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider);
    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    if (vinxRunsFromBuildTree())
        engine.addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));
    QVariantMap props;
    for (int i = 0; i < extraOptions.size() && i < stringProperties.size(); ++i)
        props.insert(stringProperties.at(i), parser.value(extraOptions.at(i)));
    engine.setInitialProperties(props);
    QStringList qmlErrors;
    QObject::connect(&engine, &QQmlEngine::warnings, &app, [&qmlErrors](const QList<QQmlError> &w) {
        for (const QQmlError &e : w)
            qmlErrors << e.toString();
    });
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QString::fromLatin1(qmlUrl)));
    // Composant principal non chargé (import ambigu, fichier QML invalide…) : sans ceci, le
    // programme restait lancé sans fenêtre, sans rien dire (Paramètres, 0.60.1).
    if (engine.rootObjects().isEmpty()) {
        vinxReportStartFailure(QString::fromLatin1(appName), qmlErrors.isEmpty() ? QStringList{QStringLiteral("composant principal non chargé")} : qmlErrors);
        return 1;
    }
    vinxAttachShadows();   // ombre des fenêtres à en-tête intégré (ADR 0065)

    if (parser.isSet(shot) && !engine.rootObjects().isEmpty()) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        const QString file = parser.value(shot);
        QTimer::singleShot(900, &app, [window, file] { QCoreApplication::exit(window && window->grabWindow().save(file) ? 0 : 2); });
    }
    return app.exec();
}
