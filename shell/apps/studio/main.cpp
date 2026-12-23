#include <QCommandLineParser>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQuickWindow>
#include <QTimer>
#include <cstdio>

#include "appmain.h"

// VinX Studio (ADR 0084) : vinx-studio [fichier.qml]
// Sans fenêtre, pour un script ou un assistant comme Claude Code :
//   --guide                    composants, règles et exemples (texte Markdown)
//   --check fichier.qml        erreurs « fichier:ligne: message », code 1 s'il y en a
//   --render image.png fichier.qml   rendu du document, sans exécuter son code
namespace {
int fail(const QString &message)
{
    fprintf(stderr, "%s\n", qPrintable(message));
    return 2;
}

bool readText(const QString &file, QString *text)
{
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly))
        return false;
    *text = QString::fromUtf8(f.readAll());
    return true;
}
}

int main(int argc, char *argv[])
{
    // Ces modes n'ont pas besoin d'écran : ils marchent aussi en SSH ou dans un conteneur.
    for (int i = 1; i < argc; ++i) {
        const QByteArray a(argv[i]);
        if (a == "--check" || a == "--guide" || a == "--render" || a.startsWith("--render="))
            qputenv("QT_QPA_PLATFORM", "offscreen");
    }
    QGuiApplication app(argc, argv);
    vinxInstallTranslator(app);
    app.setApplicationName(QStringLiteral("vinx-studio"));
    app.setApplicationDisplayName(QStringLiteral("VinX Studio"));
    app.setApplicationVersion(QStringLiteral(VINX_VERSION));
    app.setDesktopFileName(QStringLiteral("org.vinx.studio"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.vinx.studio")));

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption guide(QStringLiteral("guide"), QStringLiteral("Affiche l'aide-mémoire des composants (pour Claude) puis quitte."));
    const QCommandLineOption check(QStringLiteral("check"), QStringLiteral("Vérifie le fichier puis quitte (code 1 en cas d'erreur)."));
    const QCommandLineOption render(QStringLiteral("render"), QStringLiteral("Enregistre le rendu du fichier puis quitte."), QStringLiteral("image"));
    const QCommandLineOption shot(QStringLiteral("screenshot"), QStringLiteral("Enregistre une capture de la fenêtre puis quitte."), QStringLiteral("image"));
    const QCommandLineOption view(QStringLiteral("view"), QStringLiteral("Vue de départ : design, both ou code."), QStringLiteral("vue"), QStringLiteral("both"));
    const QCommandLineOption delay(QStringLiteral("delay"), QStringLiteral("Délai avant la capture (ms)."), QStringLiteral("ms"), QStringLiteral("1000"));
    const QCommandLineOption fresh(QStringLiteral("new"), QStringLiteral("Nouveau document : page ou widget."), QStringLiteral("type"), QStringLiteral("page"));
    parser.addOptions({fresh, guide, check, render, shot, view, delay});
    parser.addPositionalArgument(QStringLiteral("fichier"), QStringLiteral("Écran QML à ouvrir."));
    vinxAddWindowOptions(parser);
    parser.process(app);

    const QString file = parser.positionalArguments().isEmpty() ? QString() : QFileInfo(parser.positionalArguments().constFirst()).absoluteFilePath();
    QString text;
    if (parser.isSet(check) || parser.isSet(render)) {
        if (file.isEmpty())
            return fail(QStringLiteral("vinx-studio : indiquez un fichier .qml"));
        if (!readText(file, &text))
            return fail(QStringLiteral("vinx-studio : fichier illisible : ") + file);
    }

    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    if (vinxRunsFromBuildTree())
        engine.addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));
    const QString base = QStringLiteral("qrc:/qt/qml/Vinx/Studio/");

    if (parser.isSet(guide) || parser.isSet(check)) {
        QQmlComponent component(&engine, QUrl(base + QStringLiteral("Check.qml")));
        const QScopedPointer<QObject> checker(component.create());
        if (!checker)
            return fail(component.errorString());
        if (parser.isSet(guide)) {
            fputs(checker->property("guide").toString().toUtf8().constData(), stdout);
            return 0;
        }
        QVariant result;
        if (!QMetaObject::invokeMethod(checker.data(), "problems", Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, text)))
            return fail(QStringLiteral("vinx-studio : vérification impossible"));
        if (result.userType() == qMetaTypeId<QJSValue>())
            result = result.value<QJSValue>().toVariant();
        int errors = 0;
        const QVariantList list = result.toList();
        for (const QVariant &v : list) {
            const QVariantMap p = v.toMap();
            const bool note = p.value(QStringLiteral("note")).toBool();
            errors += note ? 0 : 1;
            const int line = p.value(QStringLiteral("line")).toInt();
            printf("%s:%s %s%s\n", qPrintable(file), line > 0 ? qPrintable(QString::number(line) + QLatin1Char(':')) : "", note ? "note : " : "", qPrintable(p.value(QStringLiteral("message")).toString()));
        }
        if (errors == 0)
            printf("%s: OK\n", qPrintable(file));
        return errors ? 1 : 0;
    }

    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider);
    if (parser.isSet(render))
        engine.setInitialProperties({{QStringLiteral("startText"), text}});
    else
        engine.setInitialProperties({{QStringLiteral("file"), file}, {QStringLiteral("start"), parser.value(fresh)}, {QStringLiteral("view"), parser.value(view)}});
    QStringList errors;
    QObject::connect(&engine, &QQmlEngine::warnings, &app, [&errors](const QList<QQmlError> &w) {
        for (const QQmlError &e : w)
            errors << e.toString();
    });
    engine.load(QUrl(base + (parser.isSet(render) ? QStringLiteral("Render.qml") : QStringLiteral("Main.qml"))));
    if (engine.rootObjects().isEmpty()) {
        vinxReportStartFailure(QStringLiteral("vinx-studio"), errors);
        return 1;
    }
    vinxAttachShadows();

    if (parser.isSet(shot) || parser.isSet(render)) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        const QString out = parser.isSet(render) ? parser.value(render) : parser.value(shot);
        const bool rendering = parser.isSet(render);
        QTimer::singleShot(qMax(100, parser.value(delay).toInt()), &app, [window, out, rendering] {
            const QString error = rendering && window ? window->property("error").toString() : QString();
            if (!error.isEmpty()) {
                fail(error);
                QCoreApplication::exit(1);
                return;
            }
            QCoreApplication::exit(window && window->grabWindow().save(out) ? 0 : 2);
        });
    }
    return app.exec();
}
