#pragma once
// Thème de fenêtre VinX (ADR 0024) : décoration Aurorae de KWin générée par programme, pour suivre
// le thème clair/sombre. Boutons « pastilles » à droite (réduire, agrandir, fermer), toujours en
// couleur sur la fenêtre active : orange, vert, rouge. Pure (sans E/S) : tests/tst_windowtheme.cpp.
#include <QByteArray>
#include <QColor>
#include <QMap>
#include <QString>
#include <QStringList>

namespace windowtheme {

struct Colors {
    QColor accent{0x10, 0xDD, 0x8C};   // fermeture de la fenêtre active
    QColor accentInk{0x06, 0x13, 0x0D};
    bool dark = false;
};

// Dimensions (pixels logiques) : barre de titre de 40 px, pastilles de 14 px.
constexpr int titleHeight = 26, edgeTop = 7, edgeBottom = 7, bar = edgeTop + titleHeight + edgeBottom;
constexpr int buttonWidth = 26, buttonHeight = 26, radius = 10;

inline QString hex(const QColor &c) { return c.name(QColor::HexRgb).toUpper(); }

struct Palette {
    QString bar, border, text, textInactive, neutral, neutralInactive, glyph, accent, accentInk, danger;
    QString close, maximize, minimize, glyphOnColor;
};

inline Palette palette(const Colors &c)
{
    Palette p;
    p.bar = c.dark ? "#1A1C1B" : "#F5F8F7";
    p.border = c.dark ? "#2C302E" : "#D5DDDA";
    p.text = c.dark ? "#ECECEA" : "#141414";
    p.textInactive = c.dark ? "#7A7D7A" : "#888781";
    p.neutral = c.dark ? "#3A3E3C" : "#CDD4D1";
    p.neutralInactive = c.dark ? "#2C302E" : "#E3E1DB";
    p.glyph = c.dark ? "#ECECEA" : "#141414";
    p.accent = hex(c.accent);
    p.accentInk = hex(c.accentInk);
    p.danger = "#E5484D";
    // Pastilles (choix de l'utilisateur, ADR 0024) : fermer rouge, agrandir vert, réduire orange.
    p.close = "#FF5F57";
    p.maximize = "#28C840";
    p.minimize = "#FEBC2E";
    p.glyphOnColor = "#4D1F0C";   // pictogramme sombre et chaud, lisible sur les trois couleurs
    return p;
}

inline QString rgbTriplet(const QString &h)
{
    const QColor c(h);
    return QStringLiteral("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue());
}

// Cadre (9 morceaux) : coins supérieurs arrondis, contour d'un pixel et ombre douce (maquette du
// 13/12/2026, planche 4 B : applications tierces « comme VinX »). L'ombre est dessinée dans la marge
// (Padding*) avec des dégradés, sans filtre SVG (KSvg n'en gère pas) ; Aurorae la reprend en ombre
// de fenêtre. Les coins du bas restent carrés : l'application y dessine elle-même son contenu.
constexpr int shadowSize = 18;
inline QByteArray decorationSvg(const Palette &p)
{
    QString out = QStringLiteral("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"240\" height=\"240\">\n<defs>\n");
    const int P = shadowSize;
    const QString r = QString::number(radius), h = QString::number(bar), ps = QString::number(P);
    // Dégradés : encre VinX, plus marquée sur la fenêtre active.
    for (const QString &state : {QStringLiteral(""), QStringLiteral("inactive-")}) {
        const QString a = state.isEmpty() ? QStringLiteral("0.16") : QStringLiteral("0.09");
        const QString ink = QStringLiteral("#06130D");
        auto lin = [&](const QString &id, int x1, int y1, int x2, int y2) {
            out += QStringLiteral("<linearGradient id=\"%1%2\" x1=\"%3\" y1=\"%4\" x2=\"%5\" y2=\"%6\">"
                                  "<stop offset=\"0\" stop-color=\"%7\" stop-opacity=\"0\"/><stop offset=\"1\" stop-color=\"%7\" stop-opacity=\"%8\"/></linearGradient>\n")
                       .arg(state, id).arg(x1).arg(y1).arg(x2).arg(y2).arg(ink, a);
        };
        lin(QStringLiteral("sl"), 0, 0, 1, 0);   // ombre à gauche : opaque vers la fenêtre (à droite)
        lin(QStringLiteral("sr"), 1, 0, 0, 0);
        lin(QStringLiteral("st"), 0, 0, 0, 1);
        lin(QStringLiteral("sb"), 0, 1, 0, 0);
        // Coins : dégradés radiaux placés (userSpaceOnUse) sur le centre de l'arrondi (haut) ou sur
        // l'angle de la fenêtre (bas), pour que chaque morceau garde exactement sa taille.
        const QString stop = QString::number(double(radius) / (P + radius), 'f', 3);
        auto rad = [&](const QString &id, int cx, int cy, int rr, const QString &from) {
            out += QStringLiteral("<radialGradient id=\"%1%2\" gradientUnits=\"userSpaceOnUse\" cx=\"%3\" cy=\"%4\" r=\"%5\" fx=\"%3\" fy=\"%4\">"
                                  "<stop offset=\"%6\" stop-color=\"%7\" stop-opacity=\"%8\"/><stop offset=\"1\" stop-color=\"%7\" stop-opacity=\"0\"/></radialGradient>\n")
                       .arg(state, id).arg(cx).arg(cy).arg(rr).arg(from, ink, a);
        };
        rad(QStringLiteral("ctl"), P + radius, P + radius, P + radius, stop);
        rad(QStringLiteral("ctr"), 12 - radius, P + radius, P + radius, stop);
        rad(QStringLiteral("cbl"), P + 1, 0, P, QStringLiteral("0"));
        rad(QStringLiteral("cbr"), 0, 0, P, QStringLiteral("0"));
    }
    out += QStringLiteral("</defs>\n");
    // prefix "" = fenêtre active, "inactive-" = inactive.
    // Les fenêtres agrandies (« maximized-* ») n'ont ni coins arrondis, ni contour, ni ombre.
    int y = 0;
    for (const QString &state : {QStringLiteral(""), QStringLiteral("inactive-")}) {
        const QString oy = QString::number(y);
        auto g = [&](const QString &id, const QString &body) {
            out += QStringLiteral("<g id=\"decoration-%1%2\" transform=\"translate(%3 %4)\">%5</g>\n")
                       .arg(state, id).arg(0).arg(oy).arg(body);
        };
        const QString R = QString::number(P + radius);
        const QString ht = QString::number(P + bar);
        // Coin haut-gauche ((P+12) × (P+barre)) : ombre radiale centrée sur le centre de l'arrondi.
        g("topleft", QStringLiteral("<rect width=\"%6\" height=\"%7\" fill=\"none\"/>"
                                    "<rect width=\"%6\" height=\"%8\" fill=\"url(#%10ctl)\"/>"
                                    "<rect x=\"0\" y=\"%8\" width=\"%11\" height=\"%12\" fill=\"url(#%10sl)\"/>"
                                    "<g transform=\"translate(%11 %11)\"><path d=\"M12,0H%1A%1,%1 0 0 0 0,%1V%2H12Z\" fill=\"%3\"/>"
                                    "<path d=\"M12,1H%1A%4,%4 0 0 0 1,%1V%2H12Z\" fill=\"%5\"/></g>")
                         .arg(r, h, p.border, QString::number(radius - 1), p.bar)
                         .arg(P + 12).arg(ht).arg(R).arg(state).arg(ps).arg(bar - radius));
        g("top", QStringLiteral("<rect width=\"1\" height=\"%1\" fill=\"url(#%5st)\"/>"
                                "<rect y=\"%1\" width=\"1\" height=\"1\" fill=\"%2\"/><rect y=\"%6\" width=\"1\" height=\"%3\" fill=\"%4\"/>")
                     .arg(ps, p.border, QString::number(bar - 1), p.bar, state, QString::number(P + 1)));
        g("topright", QStringLiteral("<rect width=\"%6\" height=\"%7\" fill=\"none\"/>"
                                     "<rect width=\"%6\" height=\"%8\" fill=\"url(#%10ctr)\"/>"
                                     "<rect x=\"12\" y=\"%8\" width=\"%11\" height=\"%12\" fill=\"url(#%10sr)\"/>"
                                     "<g transform=\"translate(0 %11)\"><path d=\"M0,0H2A%1,%1 0 0 1 12,%1V%2H0Z\" fill=\"%3\"/>"
                                     "<path d=\"M0,1H2A%4,%4 0 0 1 11,%1V%2H0Z\" fill=\"%5\"/></g>")
                          .arg(r, h, p.border, QString::number(radius - 1), p.bar)
                          .arg(P + 12).arg(ht).arg(R).arg(state).arg(ps).arg(bar - radius));
        // Côtés et bas : bande d'ombre + filet d'un pixel contre la fenêtre.
        g("left", QStringLiteral("<rect width=\"%1\" height=\"1\" fill=\"url(#%3sl)\"/><rect x=\"%1\" width=\"1\" height=\"1\" fill=\"%2\"/>").arg(ps, p.border, state));
        g("right", QStringLiteral("<rect width=\"1\" height=\"1\" fill=\"%2\"/><rect x=\"1\" width=\"%1\" height=\"1\" fill=\"url(#%3sr)\"/>").arg(ps, p.border, state));
        g("bottom", QStringLiteral("<rect width=\"1\" height=\"1\" fill=\"%2\"/><rect y=\"1\" width=\"1\" height=\"%1\" fill=\"url(#%3sb)\"/>").arg(ps, p.border, state));
        const QString s1 = QString::number(P + 1);
        g("bottomleft", QStringLiteral("<rect width=\"%1\" height=\"%1\" fill=\"none\"/><rect width=\"%1\" height=\"%1\" fill=\"url(#%4cbl)\"/>"
                                       "<rect x=\"%2\" width=\"1\" height=\"1\" fill=\"%3\"/>").arg(s1, ps, p.border, state));
        g("bottomright", QStringLiteral("<rect width=\"%1\" height=\"%1\" fill=\"none\"/><rect width=\"%1\" height=\"%1\" fill=\"url(#%3cbr)\"/>"
                                        "<rect width=\"1\" height=\"1\" fill=\"%2\"/>").arg(s1, p.border, state));
        g("center", QStringLiteral("<rect width=\"1\" height=\"1\" fill=\"%1\"/>").arg(p.bar));
        // Fenêtre agrandie : barre pleine, sans contour.
        for (const char *id : {"maximized-topleft", "maximized-top", "maximized-topright"})
            g(QString::fromLatin1(id), QStringLiteral("<rect width=\"1\" height=\"%1\" fill=\"%2\"/>").arg(h, p.bar));
        g("maximized-center", QStringLiteral("<rect width=\"1\" height=\"1\" fill=\"%1\"/>").arg(p.bar));
        y += 120;
    }
    out += QStringLiteral("</svg>\n");
    return out.toUtf8();
}

enum class Glyph { Close, Minimize, Maximize, Restore };

inline QString glyphPath(Glyph g)
{
    // Pictogrammes 6 × 6 centrés sur la pastille (13, 13).
    switch (g) {
    case Glyph::Close: return QStringLiteral("M10.5,10.5L15.5,15.5M15.5,10.5L10.5,15.5");
    case Glyph::Minimize: return QStringLiteral("M10,13H16");
    case Glyph::Maximize: return QStringLiteral("M13,10V16M10,13H16");
    case Glyph::Restore: return QStringLiteral("M10,13H16M13,10V16");
    }
    return {};
}

// Bouton : une pastille par état (Aurorae : préfixes active, hover, pressed, inactive, deactivated…).
inline QByteArray buttonSvg(const Palette &p, Glyph g)
{
    struct State { const char *name; QString fill; QString glyph; };
    const QString color = g == Glyph::Close ? p.close : (g == Glyph::Minimize ? p.minimize : p.maximize);
    // Enfoncée : même couleur, un peu plus sombre.
    const QString pressed = QColor(color).darker(115).name(QColor::HexRgb).toUpper();
    const QString glyph = p.glyphOnColor;
    const QList<State> states = {
        {"active", color, QString()},
        {"hover", color, glyph},
        {"pressed", pressed, glyph},
        {"inactive", p.neutralInactive, QString()},
        {"hover-inactive", color, glyph},
        {"pressed-inactive", pressed, glyph},
        {"deactivated", p.neutralInactive, QString()},
        {"deactivated-inactive", p.neutralInactive, QString()},
    };
    QString out = QStringLiteral("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%1\" height=\"%2\">\n")
                      .arg(buttonWidth * states.size()).arg(buttonHeight);
    int x = 0;
    for (const State &s : states) {
        QString body = QStringLiteral("<rect width=\"%1\" height=\"%2\" fill=\"none\"/>"
                                      "<circle cx=\"13\" cy=\"13\" r=\"7\" fill=\"%3\"/>")
                           .arg(buttonWidth).arg(buttonHeight).arg(s.fill);
        if (!s.glyph.isEmpty())
            body += QStringLiteral("<path d=\"%1\" fill=\"none\" stroke=\"%2\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" opacity=\"0.75\"/>")
                        .arg(glyphPath(g), s.glyph);
        out += QStringLiteral("<g id=\"%1-center\" transform=\"translate(%2 0)\">%3</g>\n")
                   .arg(QString::fromLatin1(s.name)).arg(x).arg(body);
        x += buttonWidth;
    }
    out += QStringLiteral("</svg>\n");
    return out.toUtf8();
}

inline QByteArray rcFile(const Palette &p)
{
    QString s;
    s += QStringLiteral("[General]\n");
    s += QStringLiteral("ActiveTextColor=%1\nInactiveTextColor=%2\n").arg(rgbTriplet(p.text), rgbTriplet(p.textInactive));
    s += QStringLiteral("TitleAlignment=Center\nTitleVerticalAlignment=Center\nAnimation=120\n");
    s += QStringLiteral("UseTextShadow=false\nHaloActive=false\nHaloInactive=false\nShadow=true\n");
    s += QStringLiteral("DecorationPosition=0\n\n[Layout]\n");
    s += QStringLiteral("BorderLeft=1\nBorderRight=1\nBorderBottom=1\nBorderTop=0\n");
    s += QStringLiteral("TitleEdgeTop=%1\nTitleEdgeBottom=%2\nTitleEdgeLeft=12\nTitleEdgeRight=10\n").arg(edgeTop).arg(edgeBottom);
    s += QStringLiteral("TitleEdgeTopMaximized=%1\nTitleEdgeBottomMaximized=%2\nTitleEdgeLeftMaximized=12\nTitleEdgeRightMaximized=10\n")
             .arg(edgeTop).arg(edgeBottom);
    s += QStringLiteral("TitleBorderLeft=8\nTitleBorderRight=8\nTitleHeight=%1\n").arg(titleHeight);
    s += QStringLiteral("ButtonWidth=%1\nButtonHeight=%2\nButtonSpacing=2\nButtonMarginTop=0\nExplicitButtonSpacer=8\n")
             .arg(buttonWidth).arg(buttonHeight);
    s += QStringLiteral("PaddingTop=%1\nPaddingBottom=%1\nPaddingLeft=%1\nPaddingRight=%1\n").arg(shadowSize);
    return s.toUtf8();
}

inline QByteArray metadataDesktop()
{
    return QByteArrayLiteral("[Desktop Entry]\nName=VinX\nComment=Fenêtres VinX OS (pastilles)\n"
                             "X-KDE-PluginInfo-Author=VinX OS\nX-KDE-PluginInfo-Name=VinX\n"
                             "X-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-License=GPL\n");
}

inline QByteArray metadataJson()
{
    return QByteArrayLiteral("{\n  \"KPlugin\": { \"Id\": \"VinX\", \"Name\": \"VinX\", \"Description\": \"Fenêtres VinX OS (pastilles)\","
                             " \"License\": \"GPL\", \"Version\": \"1.0\" }\n}\n");
}

// Fichiers du thème « VinX » (chemins relatifs au dossier aurorae/themes/VinX).
inline QMap<QString, QByteArray> themeFiles(const Colors &c)
{
    const Palette p = palette(c);
    return {
        {QStringLiteral("metadata.desktop"), metadataDesktop()},
        {QStringLiteral("metadata.json"), metadataJson()},
        {QStringLiteral("VinXrc"), rcFile(p)},
        {QStringLiteral("decoration.svg"), decorationSvg(p)},
        {QStringLiteral("close.svg"), buttonSvg(p, Glyph::Close)},
        {QStringLiteral("minimize.svg"), buttonSvg(p, Glyph::Minimize)},
        {QStringLiteral("maximize.svg"), buttonSvg(p, Glyph::Maximize)},
        {QStringLiteral("restore.svg"), buttonSvg(p, Glyph::Restore)},
    };
}

// Aperçu des fenêtres aimantées (ADR 0042) : KWin affiche ce QML quand on glisse une fenêtre contre un
// bord (moitié), un coin (quart) ou le haut (agrandir). Il remplace l'aperçu Plasma par une zone
// arrondie à la couleur d'accent, qui part de la fenêtre et glisse vers sa place. KWin le cherche dans
// <données>/kwin/outline/plasma/outline.qml (objet de contexte « outline » : active, geometry,
// unifiedGeometry, visualParentGeometry). QtQuick seul : aucune dépendance chargée dans KWin.
inline QByteArray outlineQml(const Colors &c)
{
    QColor fill = c.accent;
    fill.setAlphaF(c.dark ? 0.22 : 0.18);
    return QStringLiteral(R"(// Généré par vinx-window-theme (VinX OS, ADR 0042) : ne pas modifier.
import QtQuick
import QtQuick.Window

Window {
    id: window
    property bool animate: false
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
    color: "transparent"
    x: outline.unifiedGeometry.x
    y: outline.unifiedGeometry.y
    width: outline.unifiedGeometry.width
    height: outline.unifiedGeometry.height
    visible: outline.active

    function place(g) {
        zone.x = g.x - outline.unifiedGeometry.x
        zone.y = g.y - outline.unifiedGeometry.y
        zone.width = g.width
        zone.height = g.height
    }
    onVisibleChanged: {
        if (!visible) return
        const from = outline.visualParentGeometry
        animate = false
        place(from.width > 0 && from.height > 0 ? from : outline.geometry)
        zone.opacity = from.width > 0 ? 0.4 : 1
        animate = true
        place(outline.geometry)
        zone.opacity = 1
    }
    Connections {
        target: outline
        function onGeometryChanged() { window.place(outline.geometry) }
    }

    Item {
        id: zone
        Rectangle {
            anchors.fill: parent
            anchors.margins: 8
            radius: 14
            color: "%1"
            border.width: 2
            border.color: "%2"
        }
        Behavior on x { enabled: window.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: window.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: window.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: window.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: window.animate; NumberAnimation { duration: 120 } }
    }
}
)").arg(fill.name(QColor::HexArgb).toUpper(), hex(c.accent)).toUtf8();
}

// Chemins (relatifs au dossier de données de l'utilisateur) où KWin cherche l'aperçu : « kwin » jusqu'à
// Plasma 6.3 (Debian 13), « kwin-wayland » depuis la séparation X11/Wayland de Plasma 6.4.
inline QStringList outlinePaths()
{
    return {QStringLiteral("kwin/outline/plasma/outline.qml"), QStringLiteral("kwin-wayland/outline/plasma/outline.qml")};
}

// Applications GTK à barre de titre intégrée (Firefox, Thunderbird…) : elles dessinent leurs propres
// boutons ; on leur donne les mêmes pastilles par la feuille de style utilisateur de GTK.
inline const char *gtkBlockBegin() { return "/* VinX : pastilles des fenêtres (début, géré par vinx-window-theme) */"; }
inline const char *gtkBlockEnd() { return "/* VinX : pastilles des fenêtres (fin) */"; }

inline QString gtkCss(const Colors &c)
{
    const Palette p = palette(c);
    return QStringLiteral(
        "%1\n"
        "headerbar button.titlebutton, .titlebar button.titlebutton, window.csd button.titlebutton {\n"
        "  min-width: 14px; min-height: 14px; padding: 0; margin: 0 4px; border: none; border-radius: 50%;\n"
        "  box-shadow: none; background-image: none; color: transparent; -gtk-icon-shadow: none;\n"
        "}\n"
        "button.titlebutton.minimize { background-color: %2; }\n"
        "button.titlebutton.maximize { background-color: %3; }\n"
        "button.titlebutton.close { background-color: %4; }\n"
        "button.titlebutton:hover, button.titlebutton:active { color: %5; }\n"
        "button.titlebutton:backdrop, button.titlebutton.minimize:backdrop, button.titlebutton.maximize:backdrop,\n"
        "button.titlebutton.close:backdrop { background-color: %6; color: transparent; }\n"
        // libadwaita (GTK 4) : mêmes billes (ADR 0077).
        "windowcontrols > button { min-width: 14px; min-height: 14px; padding: 0; margin: 0 4px; border-radius: 50%; box-shadow: none; }\n"
        "windowcontrols > button > image { background: none; box-shadow: none; padding: 0; color: transparent; }\n"
        "windowcontrols > button.minimize { background-color: %2; }\n"
        "windowcontrols > button.maximize { background-color: %3; }\n"
        "windowcontrols > button.close { background-color: %4; }\n"
        "windowcontrols > button:hover > image { color: %5; }\n"
        "windowcontrols > button:backdrop:not(:hover) { background-color: %6; }\n"
        "%7\n")
        .arg(QString::fromUtf8(gtkBlockBegin()), p.minimize, p.maximize, p.close, p.glyphOnColor, p.neutralInactive,
             QString::fromUtf8(gtkBlockEnd()));
}

// Remplace (ou ajoute) le bloc VinX dans une feuille gtk.css existante, sans toucher au reste
// (KDE y écrit ses propres règles de couleurs).
inline QString mergeGtkCss(const QString &existing, const QString &block)
{
    const QString begin = QString::fromUtf8(gtkBlockBegin()), end = QString::fromUtf8(gtkBlockEnd());
    const qsizetype a = existing.indexOf(begin);
    const qsizetype b = a >= 0 ? existing.indexOf(end, a) : -1;
    if (a >= 0 && b >= 0) {
        qsizetype after = b + end.size();
        if (after < existing.size() && existing.at(after) == QLatin1Char('\n'))
            ++after;
        return existing.left(a) + block + existing.mid(after);
    }
    QString out = existing;
    if (!out.isEmpty() && !out.endsWith(QLatin1Char('\n')))
        out += QLatin1Char('\n');
    return out + block;
}

} // namespace windowtheme
