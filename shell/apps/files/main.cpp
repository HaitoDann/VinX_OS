#include <QApplication>
#include "vinxbuildtree.h"
#include "vinxi18n.h"
#include "windowshadow.h"
#include <QCommandLineParser>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>

#include "fileops.h"
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

#include "foldermodel.h"
#include "themeicons.h"
#include "quicklook.h"

// Fichiers : gestionnaire de fichiers de VinX OS. QApplication : les dialogues KIO
// (conflits de noms, « Ouvrir avec ») sont des fenêtres Qt Widgets.
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    vinxInstallTranslator(app);
    app.setApplicationName(QStringLiteral("vinx-files"));
    app.setApplicationDisplayName(QObject::tr("Fichiers"));
    app.setApplicationVersion(QStringLiteral(VINX_VERSION));
    app.setDesktopFileName(QStringLiteral("org.vinx.files"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("system-file-manager")));

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption shot(QStringLiteral("screenshot"), QStringLiteral("Enregistre une capture puis quitte."), QStringLiteral("fichier"));
    parser.addOption(shot);
    // Captures et tests : ouvre directement « Propriétés » ou « Ouvrir avec » sur un fichier (ADR 0059).
    const QCommandLineOption props(QStringLiteral("properties"), QStringLiteral("Affiche les propriétés d'un fichier."), QStringLiteral("fichier"));
    const QCommandLineOption openWith(QStringLiteral("open-with"), QStringLiteral("Affiche « Ouvrir avec » pour un fichier."), QStringLiteral("fichier"));
    parser.addOption(props);
    parser.addOption(openWith);
    // « Se connecter à un serveur » : « new » pour une adresse à taper, ou une adresse dont on demande le mot de passe.
    const QCommandLineOption connectTo(QStringLiteral("connect"), QStringLiteral("Affiche « Se connecter à un serveur »."), QStringLiteral("adresse|new"));
    parser.addOption(connectTo);
    const QCommandLineOption preview(QStringLiteral("preview"), QStringLiteral("Affiche l'aperçu rapide d'un fichier."), QStringLiteral("fichier"));
    parser.addOption(preview);
    // Outils du quotidien (ADR 0067) sur des fichiers donnés (menu du bureau) : pdf, reduce, rename, mail.
    const QCommandLineOption tool(QStringLiteral("tool"), QStringLiteral("Lance un outil sur les fichiers donnés."), QStringLiteral("pdf|reduce|rename|mail"));
    parser.addOption(tool);
    parser.addPositionalArgument(QStringLiteral("emplacement"), QStringLiteral("Dossier ou URL à ouvrir."));
    vinxAddWindowOptions(parser);
    parser.process(app);

    QUrl start = QUrl::fromLocalFile(QDir::homePath());
    QUrl extractArchive;
    if (!parser.positionalArguments().isEmpty()) {
        const QString arg = parser.positionalArguments().constFirst();
        start = QUrl::fromUserInput(arg, QDir::currentPath(), QUrl::AssumeLocalFile);
        // Un fichier passé en argument : on ouvre son dossier ; une archive y est extraite (ADR 0052).
        if (start.isLocalFile() && QFileInfo(start.toLocalFile()).isFile()) {
            if (FileOps::isArchive(start.fileName()) && !parser.isSet(tool))
                extractArchive = start;
            start = QUrl::fromLocalFile(QFileInfo(start.toLocalFile()).absolutePath());
        }
    }

    QStringList toolFiles;
    if (parser.isSet(tool))
        for (const QString &a : parser.positionalArguments())
            toolFiles << QFileInfo(a).fileName();

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider);
    engine.addImageProvider(QStringLiteral("quicklook"), new QuickLookProvider);
    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    if (vinxRunsFromBuildTree())
        engine.addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));
    auto abs = [](const QString &f) { return f.isEmpty() ? QString() : QFileInfo(f).absoluteFilePath(); };
    engine.setInitialProperties({{QStringLiteral("startUrl"), start}, {QStringLiteral("extractOnStart"), extractArchive},
                                 {QStringLiteral("propertiesOnStart"), abs(parser.value(props))},
                                 {QStringLiteral("openWithOnStart"), abs(parser.value(openWith))},
                                 {QStringLiteral("connectOnStart"), parser.value(connectTo)},
                                 {QStringLiteral("previewOnStart"), abs(parser.value(preview))},
                                 {QStringLiteral("toolOnStart"), parser.value(tool)},
                                 {QStringLiteral("toolFilesOnStart"), toolFiles}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/Vinx/Files/Main.qml")));
    vinxAttachShadows();   // ombre des fenêtres à en-tête intégré (ADR 0065)

    if (parser.isSet(shot) && !engine.rootObjects().isEmpty()) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        const QString file = parser.value(shot);
        QTimer::singleShot(1200, &app, [window, file] { QCoreApplication::exit(window && window->grabWindow().save(file) ? 0 : 2); });
    }
    return app.exec();
}
