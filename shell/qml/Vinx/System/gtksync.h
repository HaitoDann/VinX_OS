#pragma once

#include <QString>

// Applications GTK aux couleurs de VinX (ADR 0052), sans le module KDE kde-config-gtk-style :
// settings.ini (GTK 3 et 4), gtk.css (couleur d'accent) et réglages GNOME (gsettings, libadwaita).
namespace gtksync {

// Marque des fichiers écrits par VinX : un gtk.css personnel sans cette marque n'est jamais écrasé.
inline const char *marker() { return "/* Généré par VinX (Paramètres → Apparence) : ne pas modifier. */"; }

inline QString settingsIni(bool dark)
{
    return QStringLiteral("[Settings]\n"
                          "gtk-theme-name=Adwaita\n"
                          "gtk-application-prefer-dark-theme=%1\n"
                          "gtk-font-name=IBM Plex Sans 10\n"
                          "gtk-cursor-theme-name=vinx-cursors\n"
                          "gtk-cursor-theme-size=24\n"
                          "gtk-icon-theme-name=VinX\n"
                          "gtk-decoration-layout=:minimize,maximize,close\n")
        .arg(dark ? QStringLiteral("true") : QStringLiteral("false"));
}

// Couleur d'accent et gris VinX neutres (ADR 0077, variante B), en bloc délimité dans gtk.css :
// KDE y écrit aussi ses règles (@import 'colors.css') et vinx-window-theme ses billes (variante C,
// y compris windowcontrols de libadwaita). Placé à la fin, le bloc l'emporte sur colors.css.
inline const char *blockBegin() { return "/* VinX : couleurs (début, géré par Paramètres → Apparence) */"; }
inline const char *blockEnd() { return "/* VinX : couleurs (fin) */"; }

inline QString css(const QString &fill, const QString &ink, bool dark = false)
{
    // Valeurs de branding/tokens.toml ([themed] : surface_window, surface_group, surface_sunken, text, border).
    const QString window = dark ? QStringLiteral("#1A1F1D") : QStringLiteral("#FBFCFC");
    const QString view = dark ? QStringLiteral("#242A27") : QStringLiteral("#FFFFFF");
    const QString sunken = dark ? QStringLiteral("#141816") : QStringLiteral("#F0F3F2");
    const QString text = dark ? QStringLiteral("#ECECEA") : QStringLiteral("#141414");
    const QString border = dark ? QStringLiteral("rgba(255,255,255,0.07)") : QStringLiteral("#E1E6E4");
    return QString::fromUtf8(blockBegin()) + QStringLiteral("\n"
        "@define-color accent_color %1;\n"
        "@define-color accent_bg_color %1;\n"
        "@define-color accent_fg_color %2;\n"
        "@define-color theme_selected_bg_color %1;\n"
        "@define-color theme_selected_fg_color %2;\n"
        "@define-color window_bg_color %3;\n"
        "@define-color theme_bg_color %3;\n"
        "@define-color headerbar_bg_color %3;\n"
        "@define-color headerbar_backdrop_color %3;\n"
        "@define-color dialog_bg_color %3;\n"
        "@define-color sidebar_bg_color %5;\n"
        "@define-color view_bg_color %4;\n"
        "@define-color theme_base_color %4;\n"
        "@define-color card_bg_color %4;\n"
        "@define-color popover_bg_color %4;\n"
        "@define-color window_fg_color %6;\n"
        "@define-color view_fg_color %6;\n"
        "@define-color headerbar_fg_color %6;\n"
        "@define-color theme_fg_color %6;\n"
        "@define-color borders %7;\n")
        .arg(fill, ink, window, view, sunken, text, border) + QString::fromUtf8(blockEnd()) + QLatin1Char('\n');
}

// Remplace (ou ajoute à la fin) le bloc de couleurs VinX sans toucher au reste du fichier.
// Une ancienne feuille entièrement VinX (marque en tête, 0.57.0 et avant) est remplacée en entier.
inline QString merge(const QString &existing, const QString &block,
                     const QString &begin = QString::fromUtf8(blockBegin()), const QString &end = QString::fromUtf8(blockEnd()))
{
    if (existing.startsWith(QString::fromUtf8(marker())))
        return block;
    const qsizetype a = existing.indexOf(begin);
    const qsizetype b = a >= 0 ? existing.indexOf(end, a) : -1;
    if (a >= 0 && b >= 0) {
        qsizetype after = b + end.size();
        if (after < existing.size() && existing.at(after) == QLatin1Char('\n'))
            ++after;
        return existing.left(a) + existing.mid(after) + block;   // toujours en dernier
    }
    QString out = existing;
    if (!out.isEmpty() && !out.endsWith(QLatin1Char('\n')))
        out += QLatin1Char('\n');
    return out + block;
}

// Firefox (maquette du 13/12/2026, planche 2 A) : billes VinX dans la barre d'onglets. La règle système
// (policies.json, « default ») ne suffit pas quand le profil a déjà sa valeur : VinX écrit son bloc
// dans le user.js de chaque profil, relu par Firefox à chaque démarrage.
inline const char *firefoxBegin() { return "// VinX : réglages (début, géré par vinx-shell)"; }
inline const char *firefoxEnd() { return "// VinX : réglages (fin)"; }
inline QString firefoxUserJs()
{
    return QString::fromUtf8(firefoxBegin()) + QStringLiteral("\n"
        "user_pref(\"widget.gtk.non-native-titlebar-buttons.enabled\", false);\n"
        "user_pref(\"browser.tabs.inTitlebar\", 1);\n"
        "user_pref(\"toolkit.legacyUserProfileCustomizations.stylesheets\", true);\n") + QString::fromUtf8(firefoxEnd()) + QLatin1Char('\n');
}
inline QString mergeFirefox(const QString &existing)
{
    return merge(existing, firefoxUserJs(), QString::fromUtf8(firefoxBegin()), QString::fromUtf8(firefoxEnd()));
}

// Firefox dessine ses boutons de fenêtre lui-même, sans tenir compte de gtk.css (constaté sur le portable
// le 15/12/2026) : les billes sont posées par sa feuille userChrome.css (chrome/ du profil).
inline const char *firefoxCssBegin() { return "/* VinX : billes des fenêtres (début, géré par vinx-shell) */"; }
inline const char *firefoxCssEnd() { return "/* VinX : billes des fenêtres (fin) */"; }
inline QString firefoxUserChrome()
{
    return QString::fromUtf8(firefoxCssBegin()) + QStringLiteral("\n"
        ".titlebar-buttonbox .titlebar-button { appearance: none !important; background: none !important; padding: 0 5px !important; }\n"
        ".titlebar-buttonbox .titlebar-button > .toolbarbutton-icon { appearance: none !important; width: 14px !important; height: 14px !important;\n"
        "  min-width: 14px !important; padding: 0 !important; border-radius: 50% !important; list-style-image: none !important;\n"
        "  background-image: none !important; fill-opacity: 0 !important; stroke: none !important; }\n"
        ".titlebar-min > .toolbarbutton-icon { background-color: #FEBC2E !important; }\n"
        ".titlebar-max > .toolbarbutton-icon, .titlebar-restore > .toolbarbutton-icon { background-color: #28C840 !important; }\n"
        ".titlebar-close > .toolbarbutton-icon { background-color: #FF5F57 !important; }\n"
        ".titlebar-button:hover > .toolbarbutton-icon { filter: brightness(0.92) !important; }\n"
        ":root:-moz-window-inactive .titlebar-buttonbox .titlebar-button > .toolbarbutton-icon { background-color: #CDD4D1 !important; }\n")
        + QString::fromUtf8(firefoxCssEnd()) + QLatin1Char('\n');
}
inline QString mergeFirefoxCss(const QString &existing)
{
    return merge(existing, firefoxUserChrome(), QString::fromUtf8(firefoxCssBegin()), QString::fromUtf8(firefoxCssEnd()));
}

// Accent nommé le plus proche, pour libadwaita (org.gnome.desktop.interface accent-color).
inline QString adwaitaAccent(const QString &vinxId)
{
    if (vinxId == QLatin1String("lagon")) return QStringLiteral("blue");
    if (vinxId == QLatin1String("turquoise")) return QStringLiteral("teal");
    if (vinxId == QLatin1String("citron")) return QStringLiteral("yellow");
    if (vinxId == QLatin1String("ambre")) return QStringLiteral("orange");
    if (vinxId == QLatin1String("corail")) return QStringLiteral("red");
    if (vinxId == QLatin1String("framboise")) return QStringLiteral("pink");
    if (vinxId == QLatin1String("graphite")) return QStringLiteral("slate");
    return QStringLiteral("green");
}

} // namespace gtksync
