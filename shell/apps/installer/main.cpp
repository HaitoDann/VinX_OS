#include "vinxi18n.h"
#include "vinxbuildtree.h"
#include "themeicons.h"

#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

// Installer (ADR 0063) : vinx-installer fichier.deb|fichier.AppImage|fichier.flatpakref
int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    vinxInstallTranslator(app);
    app.setApplicationName(QStringLiteral("vinx-installer"));
    app.setApplicationVersion(QStringLiteral(VINX_VERSION));
    app.setDesktopFileName(QStringLiteral("org.vinx.installer"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.vinx.installer")));

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption shot(QStringLiteral("screenshot"), QStringLiteral("Enregistre une capture puis quitte."), QStringLiteral("fichier"));
    // Captures : délai avant la capture (examen du fichier), en millisecondes.
    const QCommandLineOption delay(QStringLiteral("delay"), QStringLiteral("Délai avant la capture (ms)."), QStringLiteral("ms"), QStringLiteral("2500"));
    parser.addOptions({shot, delay});
    parser.addPositionalArgument(QStringLiteral("fichier"), QStringLiteral("Paquet .deb, AppImage ou .flatpakref à installer."));
    parser.process(app);

    QString file;
    if (!parser.positionalArguments().isEmpty()) {
        const QUrl url = QUrl::fromUserInput(parser.positionalArguments().constFirst(), QDir::currentPath(), QUrl::AssumeLocalFile);
        file = url.isLocalFile() ? url.toLocalFile() : parser.positionalArguments().constFirst();
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider);
    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    if (vinxRunsFromBuildTree())
        engine.addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));
    engine.setInitialProperties({{QStringLiteral("file"), file}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/Vinx/Installer/Main.qml")));

    if (parser.isSet(shot) && !engine.rootObjects().isEmpty()) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        const QString out = parser.value(shot);
        QTimer::singleShot(parser.value(delay).toInt(), &app, [window, out] { QCoreApplication::exit(window && window->grabWindow().save(out) ? 0 : 2); });
    }
    return app.exec();
}
