// vinx-shell — shell de bureau de VinX OS.
//
// Session Wayland (KWin) : la barre et sa couche de panneaux sont des surfaces layer-shell.
// Ailleurs (X11, développement, --preview) : une seule fenêtre d'aperçu.

#include <cstdio>
#include "vinxbuildtree.h"
#include <cstdlib>
#include <QCommandLineParser>
#include "vinxi18n.h"
#include "themeicons.h"   // image://theme/<nom>, commun avec les applications
#include <QDir>
#include <QHash>
#include <QPointer>
#include <QScreen>
#include <QQmlProperty>
#include <QRegion>
#include <functional>
#include <QApplication>
#include <QProcess>
#include <QGuiApplication>
#include <QIcon>
#include <QQuickImageProvider>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QTimer>
#include <QJSValue>

#ifdef VINX_HAVE_LAYERSHELL
#include <LayerShellQt/Window>

static void configureLayer(QWindow *window, LayerShellQt::Window::Layer level, LayerShellQt::Window::Anchors anchors,
                           int exclusiveZone, LayerShellQt::Window::KeyboardInteractivity keyboard, const QString &scope)
{
    auto *layer = LayerShellQt::Window::get(window);
    layer->setLayer(level);
    layer->setAnchors(anchors);
    layer->setExclusiveZone(exclusiveZone);
    layer->setKeyboardInteractivity(keyboard);
    layer->setScope(scope);
}
#endif

#ifdef VINX_HAVE_KWINDOWEFFECTS
#include <KWindowEffects>
#include <QPainterPath>
// Effet verre (ADR 0061) : flou de KWin derrière une zone de la fenêtre (propriété QML « rectProperty »,
// ou toute la fenêtre), seulement si sa propriété « glass » est vraie. Coins arrondis selon « radius ».
static void watchBlur(QWindow *window, const char *rectProperty, qreal radius)
{
    auto *timer = new QTimer(window);
    timer->setSingleShot(true);
    timer->setInterval(0);
    QObject::connect(timer, &QTimer::timeout, window, [window, rectProperty, radius] {
        const bool on = window->property("glass").toBool();
        const QRect r = rectProperty ? window->property(rectProperty).toRectF().toRect() : QRect(QPoint(0, 0), window->size());
        QRegion region;
        if (on && !r.isEmpty()) {
            QPainterPath path;
            path.addRoundedRect(QRectF(r), radius, radius);
            region = QRegion(path.toFillPolygon().toPolygon());
        }
        KWindowEffects::enableBlurBehind(window, on && !region.isEmpty(), region);
    });
    QQmlProperty(window, QStringLiteral("glass")).connectNotifySignal(timer, SLOT(start()));
    if (rectProperty)
        QQmlProperty(window, QString::fromLatin1(rectProperty)).connectNotifySignal(timer, SLOT(start()));
    QObject::connect(window, &QWindow::widthChanged, timer, qOverload<>(&QTimer::start));
    QObject::connect(window, &QWindow::heightChanged, timer, qOverload<>(&QTimer::start));
    timer->start();
}
#else
static void watchBlur(QWindow *, const char *, qreal) {}
#endif

int main(int argc, char *argv[])
{
    // QApplication (et non QGuiApplication) : les menus d'application importés en DBusMenu
    // (menu global) sont des QMenu, qui exigent une application « widgets ».
    QApplication app(argc, argv);
    // Captures hors écran (vinx-dev rapport) : les commandes lancées (kscreen-doctor…) doivent
    // voir le vrai bureau, pas l'écran factice de la plateforme « offscreen ». Seulement pour le rapport
    // (VINX_CAPTURE_LIVE=1) : pendant les tests de construction, il n'y a pas de vrai bureau et
    // kscreen-doctor s'arrêtait brutalement à chaque appel.
    if (QGuiApplication::platformName() == QLatin1String("offscreen") && qEnvironmentVariableIntValue("VINX_CAPTURE_LIVE") == 1)
        qunsetenv("QT_QPA_PLATFORM");
    vinxInstallTranslator(app);
    app.setApplicationName(QStringLiteral("vinx-shell"));
    app.setApplicationVersion(QStringLiteral(VINX_VERSION));
    app.setDesktopFileName(QStringLiteral("org.vinx.shell"));
    app.setQuitOnLastWindowClosed(false);

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Shell de bureau de VinX OS"));
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption preview(QStringLiteral("preview"), QStringLiteral("Affiche le shell dans une fenêtre d'aperçu."));
    const QCommandLineOption light(QStringLiteral("light"), QStringLiteral("Démarre en thème clair."));
    const QCommandLineOption open(QStringLiteral("open"), QStringLiteral("Ouvre un panneau : system, control ou calendar."), QStringLiteral("panneau"));
    const QCommandLineOption shot(QStringLiteral("screenshot"), QStringLiteral("Aperçu : enregistre une capture puis quitte."), QStringLiteral("fichier"));
    const QCommandLineOption demo(QStringLiteral("demo"), QStringLiteral("Aperçu : simule quelques fenêtres ouvertes."));
    parser.addOptions({preview, light, open, shot, demo});
    parser.process(app);

    if (QIcon::themeName().isEmpty() || QIcon::themeName() == QLatin1String("hicolor"))
        QIcon::setThemeName(QStringLiteral("VinX"));   // hérite de Breeze et hicolor

    QQmlEngine engine;
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider);
    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    if (vinxRunsFromBuildTree())
        engine.addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));

    // Les composants vivent dans le plugin du module Vinx.Shell : on les instancie via un import.
    const auto create = [&engine](const char *type, const QVariantMap &props = {}) -> QWindow * {
        QQmlComponent component(&engine);
        component.setData(QByteArray("import Vinx.Shell\n") + type + " {}", QUrl());
        QObject *object = component.isReady() ? component.createWithInitialProperties(props) : nullptr;
        if (!object)
            qCritical().noquote() << "vinx-shell: impossible de créer" << type << component.errorString();
        return qobject_cast<QWindow *>(object);
    };

    bool layerShell = false;
#ifdef VINX_HAVE_LAYERSHELL
    layerShell = !parser.isSet(preview) && !parser.isSet(shot) && QGuiApplication::platformName().startsWith(QLatin1String("wayland"));
#endif

    if (!layerShell) {
        app.setQuitOnLastWindowClosed(true);
        auto *window = qobject_cast<QQuickWindow *>(create("Preview", {
            {QStringLiteral("startLight"), parser.isSet(light)},
            {QStringLiteral("startOpen"), parser.value(open)},
            {QStringLiteral("demo"), parser.isSet(demo)},
        }));
        if (!window)
            return 1;
        if (parser.isSet(shot)) {
            const QString file = parser.value(shot);
            QTimer::singleShot(qEnvironmentVariableIntValue("VINX_SCREENSHOT_DELAY") > 0 ? qEnvironmentVariableIntValue("VINX_SCREENSHOT_DELAY") : 900, &app, [window, file] {
                const bool ok = window && window->grabWindow().save(file);
                // Mode capture (aperçus, CI) : on quitte sans détruire le moteur QML ni les modèles
                // KDE (libtaskmanager), dont la destruction plantait par intermittence sous Qt 6.8.
                std::fflush(nullptr);
                std::_Exit(ok ? 0 : 2);
            });
        }
        return app.exec();
    }

#ifdef VINX_HAVE_LAYERSHELL
    using LSW = LayerShellQt::Window;
    // Ce processus est le serveur de notifications de la session (org.freedesktop.Notifications).
    qputenv("VINX_SHELL_PROCESS", "1");
    const auto all = LSW::Anchors(LSW::AnchorTop | LSW::AnchorBottom | LSW::AnchorLeft | LSW::AnchorRight);
    const auto onScreen = [](QScreen *screen, bool primary = true) {
        return QVariantMap{{QStringLiteral("screen"), QVariant::fromValue(screen)}, {QStringLiteral("isPrimary"), primary}};
    };

    // ---------- Par écran : fond d'écran, barre, couche des panneaux ----------
    struct ScreenWindows {
        QPointer<QWindow> background, bar, panels;
        QList<QPointer<QWindow>> corners;
    };
    QHash<QScreen *, ScreenWindows> perScreen;

    const auto addScreen = [&](QScreen *screen) {
        if (perScreen.contains(screen))
            return;
        const bool primary = screen == QGuiApplication::primaryScreen();
        ScreenWindows w;
        w.background = create("BackgroundWindow", {{QStringLiteral("screen"), QVariant::fromValue(screen)}});
        w.bar = create("TopBarWindow", {{QStringLiteral("screen"), QVariant::fromValue(screen)}, {QStringLiteral("isPrimary"), primary}});
        w.panels = create("PopupWindow", onScreen(screen, primary));
        if (!w.background || !w.bar || !w.panels)
            return;
        // Fond : sous toutes les fenêtres ; clavier à la demande (note rapide du bureau).
        configureLayer(w.background, LSW::LayerBackground, all, -1, LSW::KeyboardInteractivityOnDemand, QStringLiteral("vinx-background"));
        // Barre : en haut sur toute la largeur, réserve sa hauteur.
        configureLayer(w.bar, LSW::LayerTop, LSW::Anchors(LSW::AnchorTop | LSW::AnchorLeft | LSW::AnchorRight),
                       w.bar->height(), LSW::KeyboardInteractivityOnDemand, QStringLiteral("vinx-topbar"));
        // Panneaux : plein écran au-dessus de tout, clavier exclusif tant qu'ils sont visibles.
        configureLayer(w.panels, LSW::LayerOverlay, all, -1, LSW::KeyboardInteractivityExclusive, QStringLiteral("vinx-panels"));
        // Coins arrondis (ADR 0061) : un quart de cercle noir par angle, sans clic ni zone réservée.
        const LSW::Anchors cornerAnchors[4] = {LSW::Anchors(LSW::AnchorTop | LSW::AnchorLeft), LSW::Anchors(LSW::AnchorTop | LSW::AnchorRight),
                                               LSW::Anchors(LSW::AnchorBottom | LSW::AnchorLeft), LSW::Anchors(LSW::AnchorBottom | LSW::AnchorRight)};
        for (int c = 0; c < 4; ++c) {
            QWindow *corner = create("ScreenCorner", {{QStringLiteral("screen"), QVariant::fromValue(screen)}, {QStringLiteral("corner"), c}});
            if (!corner)
                continue;
            configureLayer(corner, LSW::LayerOverlay, cornerAnchors[c], -1, LSW::KeyboardInteractivityNone, QStringLiteral("vinx-corner"));
            corner->setMask(QRegion(0, 0, 1, 1));
            auto *sync = new QTimer(corner);
            sync->setSingleShot(true);
            sync->setInterval(0);
            QObject::connect(sync, &QTimer::timeout, corner, [corner] { corner->setVisible(corner->property("wanted").toBool()); });
            QQmlProperty(corner, QStringLiteral("wanted")).connectNotifySignal(sync, SLOT(start()));
            sync->start();
            w.corners << corner;
        }
        qInfo("vinx-shell: coins arrondis : %lld surface(s) sur %s", qlonglong(w.corners.size()), qPrintable(screen->name()));
        watchBlur(w.bar, nullptr, 0);
        watchBlur(w.panels, "blurRect", 12);
        w.background->show();
        w.bar->show();
        perScreen.insert(screen, w);
    };
    const auto removeScreen = [&](QScreen *screen) {
        const ScreenWindows w = perScreen.take(screen);
        for (QWindow *win : {w.background.data(), w.bar.data(), w.panels.data()})
            if (win)
                win->deleteLater();
        for (const QPointer<QWindow> &c : w.corners)
            if (c)
                c->deleteLater();
    };
    for (QScreen *screen : QGuiApplication::screens())
        addScreen(screen);
    QObject::connect(&app, &QGuiApplication::screenAdded, &app, addScreen);
    QObject::connect(&app, &QGuiApplication::screenRemoved, &app, removeScreen);

    // ---------- Écran principal : dock et bulles de notification ----------
    QPointer<QWindow> dock, toasts, osd;
    std::function<void()> placeOnPrimaryRef;
    const auto placeOnPrimary = [&]() {
        QScreen *primary = QGuiApplication::primaryScreen();
        if (dock) dock->deleteLater();
        if (toasts) toasts->deleteLater();
        if (osd) osd->deleteLater();
        dock = create("DockWindow", {{QStringLiteral("screen"), QVariant::fromValue(primary)}});
        toasts = create("ToastWindow", {{QStringLiteral("screen"), QVariant::fromValue(primary)}});
        if (!dock || !toasts)
            return;
        // Dock : en bas au centre ; réserve la hauteur de son plateau.
        const bool vertical = dock->property("vertical").toBool();
        configureLayer(dock, LSW::LayerTop, LSW::Anchors(vertical ? LSW::AnchorLeft : LSW::AnchorBottom), dock->property("exclusiveZone").toInt(),
                       LSW::KeyboardInteractivityNone, QStringLiteral("vinx-dock"));
        // Masquage automatique : zone réservée et zone sensible suivent l'état du dock.
        QWindow *dockWindow = dock;
        const auto syncDock = [dockWindow] {
            if (auto *layer = LayerShellQt::Window::get(dockWindow))
                layer->setExclusiveZone(dockWindow->property("exclusiveZone").toInt());
            QRegion mask;
            QVariant raw = dockWindow->property("inputRects");
            if (raw.userType() == qMetaTypeId<QJSValue>())
                raw = raw.value<QJSValue>().toVariant();
            const QVariantList v = raw.toList();
            for (qsizetype i = 0; i + 3 < v.size(); i += 4)
                mask += QRectF(v[i].toReal(), v[i + 1].toReal(), v[i + 2].toReal(), v[i + 3].toReal()).toRect();
            dockWindow->setMask(mask.isEmpty() ? QRegion(dockWindow->property("inputRect").toRectF().toRect()) : mask);
        };
        auto *syncTimer = new QTimer(dock);   // regroupe les changements d'une même passe
        syncTimer->setSingleShot(true);
        syncTimer->setInterval(0);
        QObject::connect(syncTimer, &QTimer::timeout, dock, syncDock);
        QQmlProperty(dock, QStringLiteral("exclusiveZone")).connectNotifySignal(syncTimer, SLOT(start()));
        QQmlProperty(dock, QStringLiteral("inputRect")).connectNotifySignal(syncTimer, SLOT(start()));
        QQmlProperty(dock, QStringLiteral("inputRects")).connectNotifySignal(syncTimer, SLOT(start()));
        syncDock();
        watchBlur(dock, "inputRect", 16);
        // Changement de position (bas / gauche) : la surface est recréée avec le nouvel ancrage.
        auto *replace = new QTimer(dock);
        replace->setSingleShot(true);
        QObject::connect(replace, &QTimer::timeout, &app, [&placeOnPrimaryRef] { placeOnPrimaryRef(); });
        QQmlProperty(dock, QStringLiteral("vertical")).connectNotifySignal(replace, SLOT(start()));
        // Bulles : en haut à droite, sous la barre, sans zone réservée.
        configureLayer(toasts, LSW::LayerTop, LSW::Anchors(LSW::AnchorTop | LSW::AnchorRight), 0,
                       LSW::KeyboardInteractivityNone, QStringLiteral("vinx-notifications"));
        dock->show();
        toasts->show();
        // Bulles volume/luminosité (ADR 0028) : en bas au centre, au-dessus du dock (sa zone réservée
        // est respectée), par-dessus les fenêtres ; aucun clic ni clavier (zone de saisie minimale).
        osd = create("OsdWindow", {{QStringLiteral("screen"), QVariant::fromValue(primary)}});
        if (osd) {
            configureLayer(osd, LSW::LayerOverlay, LSW::Anchors(LSW::AnchorBottom), 0,
                           LSW::KeyboardInteractivityNone, QStringLiteral("vinx-osd"));
            osd->setMask(QRegion(0, 0, 1, 1));
            osd->show();
        }
    };
    placeOnPrimaryRef = placeOnPrimary;
    placeOnPrimary();
    QObject::connect(&app, &QGuiApplication::primaryScreenChanged, &app, placeOnPrimary);
    // Repère dans le journal : le bureau est affiché (utilisé par le test de démarrage de l'ISO).
    qInfo("vinx-shell: prêt (%lld écran(s))", qlonglong(QGuiApplication::screens().size()));
    QProcess::startDetached(QStringLiteral("logger"), {QStringLiteral("-t"), QStringLiteral("vinx-shell"), QStringLiteral("prêt")});
#endif
    return app.exec();
}
