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

// Couleur d'accent : sélection et boutons d'action (GTK 3 Adwaita et libadwaita).
// Gris VinX neutres pour les surfaces (ADR 0077, variante B) et boutons de fenêtre en billes VinX
// dans la barre de l'application elle-même (variante C : Firefox, GTK 3, libadwaita), sans barre en plus.
inline QString css(const QString &fill, const QString &ink, bool dark = false)
{
    // Valeurs de branding/tokens.toml ([themed] : surface_window, surface_group, surface_sunken, text, border).
    const QString window = dark ? QStringLiteral("#1A1F1D") : QStringLiteral("#FBFCFC");
    const QString view = dark ? QStringLiteral("#242A27") : QStringLiteral("#FFFFFF");
    const QString sunken = dark ? QStringLiteral("#141816") : QStringLiteral("#F0F3F2");
    const QString text = dark ? QStringLiteral("#ECECEA") : QStringLiteral("#141414");
    const QString border = dark ? QStringLiteral("rgba(255,255,255,0.07)") : QStringLiteral("#E1E6E4");
    const QString idle = dark ? QStringLiteral("#3A3E3C") : QStringLiteral("#CDD4D1");
    return QString::fromUtf8(marker()) + QStringLiteral("\n"
        "@define-color accent_color %1;\n"
        "@define-color accent_bg_color %1;\n"
        "@define-color accent_fg_color %2;\n"
        "@define-color theme_selected_bg_color %1;\n"
        "@define-color theme_selected_fg_color %2;\n"
        "@define-color window_bg_color %3;\n"
        "@define-color theme_bg_color %3;\n"
        "@define-color headerbar_bg_color %3;\n"
        "@define-color headerbar_backdrop_color %3;\n"
        "@define-color sidebar_bg_color %5;\n"
        "@define-color view_bg_color %4;\n"
        "@define-color theme_base_color %4;\n"
        "@define-color card_bg_color %4;\n"
        "@define-color popover_bg_color %4;\n"
        "@define-color dialog_bg_color %3;\n"
        "@define-color window_fg_color %6;\n"
        "@define-color view_fg_color %6;\n"
        "@define-color headerbar_fg_color %6;\n"
        "@define-color theme_fg_color %6;\n"
        "@define-color borders %7;\n"
        "\n"
        "/* Billes VinX : réduire, agrandir, fermer, à droite (ADR 0077). */\n"
        "headerbar button.titlebutton, .titlebar button.titlebutton, windowcontrols > button {\n"
        "  min-width: 14px; min-height: 14px; padding: 0; margin: 0 4px; border: none; border-radius: 50%;\n"
        "  background-image: none; box-shadow: none; color: transparent; -gtk-icon-shadow: none; }\n"
        "windowcontrols > button > image, button.titlebutton image {\n"
        "  min-width: 14px; min-height: 14px; padding: 0; margin: 0; background: none; box-shadow: none;\n"
        "  -gtk-icon-size: 10px; color: transparent; }\n"
        "button.titlebutton.close, windowcontrols > button.close { background-color: #FF5F57; }\n"
        "button.titlebutton.minimize, windowcontrols > button.minimize { background-color: #FEBC2E; }\n"
        "button.titlebutton.maximize, windowcontrols > button.maximize { background-color: #28C840; }\n"
        "button.titlebutton:hover image, windowcontrols > button:hover > image { color: #4D1F0C; }\n"
        "button.titlebutton:backdrop:not(:hover), windowcontrols > button:backdrop:not(:hover) { background-color: %8; }\n")
        .arg(fill, ink, window, view, sunken, text, border, idle);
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
