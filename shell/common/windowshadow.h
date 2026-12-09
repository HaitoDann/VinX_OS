#pragma once

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QWindow>

// Options des coins de fenêtre (ADR 0069), lues par WindowChrome dans les arguments :
// --square-corners (coins carrés), --corners (coins forcés, même en rendu hors écran).
inline void vinxAddWindowOptions(QCommandLineParser &parser)
{
    parser.addOption(QCommandLineOption(QStringLiteral("corners"), QStringLiteral("Coins arrondis forcés (vérification).")));
    parser.addOption(QCommandLineOption(QStringLiteral("square-corners"), QStringLiteral("Coins de fenêtre carrés.")));
}

// Ombre des fenêtres VinX sans décoration KWin (en-tête intégré, ADR 0064-0065) : KWin ne dessine
// l'ombre que pour les fenêtres décorées ; l'application lui fournit donc la sienne (protocole
// d'ombre de KDE, KWindowShadow), coins arrondis de 12 px. Sans KF6 WindowSystem : pas d'ombre.
#ifdef VINX_HAVE_KWINDOWSHADOW
#include <KWindowShadow>
#include <QPainter>
#include <QPainterPath>

namespace vinxshadow {

constexpr int kExtent = 56;   // portée de l'ombre (ADR 0074 : grande ombre douce de la fenêtre active)
constexpr int kRadius = 12;   // coins de la fenêtre

// Image carrée : ombre floue d'un rectangle arrondi centré (flou par boîtes successives sur l'alpha).
// Fenêtre active : ombre profonde et décalée vers le bas ; inactive : ombre courte et légère
// (point 2 du nouveau look ; le filet d'un pixel est dessiné par WindowChrome).
inline QImage image(bool dark, bool active)
{
    const int core = 2 * kRadius + 1;
    const int size = core + 2 * kExtent;
    QImage alpha(size, size, QImage::Format_Alpha8);
    alpha.fill(0);
    {
        QPainter p(&alpha);
        p.setRenderHint(QPainter::Antialiasing);
        QPainterPath path;
        const int dy = active ? 16 : 3;
        path.addRoundedRect(QRectF(kExtent, kExtent + dy, core, core - dy), kRadius, kRadius);   // décalée vers le bas
        p.fillPath(path, active ? QColor(6, 19, 13, dark ? 190 : 120) : QColor(6, 19, 13, dark ? 100 : 36));
    }
    // Flou : trois passes de boîte horizontale + verticale (approche une gaussienne).
    const int r = active ? kExtent * 2 / 5 : kExtent / 7;
    for (int pass = 0; pass < 3; ++pass) {
        for (int dir = 0; dir < 2; ++dir) {
            QImage out(size, size, QImage::Format_Alpha8);
            for (int y = 0; y < size; ++y)
                for (int x = 0; x < size; ++x) {
                    int sum = 0, n = 0;
                    for (int k = -r; k <= r; ++k) {
                        const int xx = dir == 0 ? x + k : x, yy = dir == 0 ? y : y + k;
                        if (xx < 0 || yy < 0 || xx >= size || yy >= size) { ++n; continue; }
                        sum += alpha.constScanLine(yy)[xx];
                        ++n;
                    }
                    out.scanLine(y)[x] = uchar(sum / n);
                }
            alpha = out;
        }
    }
    // L'intérieur (sous la fenêtre) est vidé : seule la partie qui dépasse compte.
    QImage argb(size, size, QImage::Format_ARGB32_Premultiplied);
    argb.fill(Qt::transparent);
    for (int y = 0; y < size; ++y)
        for (int x = 0; x < size; ++x) {
            const int a = alpha.constScanLine(y)[x];
            reinterpret_cast<QRgb *>(argb.scanLine(y))[x] = qPremultiply(qRgba(0, 0, 0, a));
        }
    return argb;
}

inline KWindowShadowTile::Ptr tile(const QImage &img, const QRect &r)
{
    auto t = KWindowShadowTile::Ptr::create();
    t->setImage(img.copy(r));
    return t;
}

inline void attach(QWindow *window)
{
    if (!window || !(window->flags() & Qt::FramelessWindowHint))
        return;
    auto *shadow = new KWindowShadow(window);
    const auto build = [shadow, window] {
        const bool dark = window->property("vinxDarkShadow").toBool();
        static QImage cache[2][2];
        QImage &img = cache[dark][window->isActive()];
        if (img.isNull())
            img = image(dark, window->isActive());
        const int c = kExtent + kRadius;   // taille des coins
        const int s = img.width();
        shadow->setTopLeftTile(tile(img, QRect(0, 0, c, c)));
        shadow->setTopTile(tile(img, QRect(c, 0, 1, c)));
        shadow->setTopRightTile(tile(img, QRect(s - c, 0, c, c)));
        shadow->setRightTile(tile(img, QRect(s - c, c, c, 1)));
        shadow->setBottomRightTile(tile(img, QRect(s - c, s - c, c, c)));
        shadow->setBottomTile(tile(img, QRect(c, s - c, 1, c)));
        shadow->setBottomLeftTile(tile(img, QRect(0, s - c, c, c)));
        shadow->setLeftTile(tile(img, QRect(0, c, c, 1)));
        shadow->setPadding(QMargins(kExtent, kExtent, kExtent, kExtent));
        shadow->setWindow(window);
    };
    // L'ombre se crée quand la surface existe, disparaît quand la fenêtre est agrandie.
    const auto sync = [shadow, window, build] {
        const bool wanted = window->isVisible() && !(window->windowStates() & (Qt::WindowMaximized | Qt::WindowFullScreen));
        if (wanted && !shadow->isCreated()) { build(); shadow->create(); }
        else if (!wanted && shadow->isCreated()) shadow->destroy();
    };
    QObject::connect(window, &QWindow::visibleChanged, window, sync);
    // Fenêtre activée ou désactivée : ombre profonde ou courte (les tuiles sont refaites).
    QObject::connect(window, &QWindow::activeChanged, window, [shadow, sync] {
        if (shadow->isCreated()) shadow->destroy();
        sync();
    });
    QObject::connect(window, &QWindow::windowStateChanged, window, sync);
    sync();
}

} // namespace vinxshadow

inline void vinxAttachShadows()
{
    if (!QGuiApplication::platformName().startsWith(QLatin1String("wayland")))
        return;
    for (QWindow *w : QGuiApplication::topLevelWindows())
        vinxshadow::attach(w);
}
#else
inline void vinxAttachShadows() {}
#endif
