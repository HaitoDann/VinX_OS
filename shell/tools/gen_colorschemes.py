#!/usr/bin/env python3
"""Génère les schémas de couleurs Qt/KDE « VinX clair » et « VinX sombre » depuis branding/tokens.toml.

Habillage des applications tierces en gris VinX neutres (ADR 0077, variante B) : surfaces et textes
de VinX, accent seulement sur la sélection et les éléments actifs.
Usage : gen_colorschemes.py <tokens.toml> <dossier color-schemes>
"""
import os
import sys
import tomllib


def rgb(h):
    h = h.lstrip("#")[:6]
    return ",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def scheme(t, dark):
    i = 0 if dark else 1
    th = t["themed"]
    acc = t["accents"]["vert"] if "accents" in t and "vert" in t["accents"] else {"fill": "#10DD8C", "ink": "#06130D", "text": "#0A7A4E"}
    fill, ink = acc["fill"], acc["ink"]
    green = fill if dark else acc.get("text", "#0A7A4E")
    fg, fg2 = th["text"][i], th["text_secondary"][i]
    window, view, sunken, group = th["surface_window"][i], th["surface_group"][i], th["surface_sunken"][i], th["surface_group"][i]
    button = "#2C332F" if dark else "#E9EEEC"
    common = (f"ForegroundNormal={rgb(fg)}\nForegroundInactive={rgb(fg2)}\nForegroundActive={rgb(green)}\n"
              f"ForegroundLink={rgb(green)}\nForegroundVisited={rgb(green)}\n"
              f"ForegroundNegative={'235,90,95' if dark else '205,55,60'}\nForegroundNeutral={'230,170,60' if dark else '175,125,25'}\n"
              f"ForegroundPositive={rgb(green)}\nDecorationFocus={rgb(fill)}\nDecorationHover={rgb(fill)}\n")
    def sect(name, bg, alt):
        return f"[Colors:{name}]\nBackgroundNormal={rgb(bg)}\nBackgroundAlternate={rgb(alt)}\n{common}\n"
    sel = "".join(f"{k}={rgb(ink)}\n" for k in ("ForegroundNormal", "ForegroundInactive", "ForegroundActive", "ForegroundLink",
                                              "ForegroundVisited", "ForegroundNegative", "ForegroundNeutral", "ForegroundPositive"))
    name = "VinXDark" if dark else "VinXLight"
    return (f"# Généré par shell/tools/gen_colorschemes.py depuis branding/tokens.toml : ne pas modifier.\n"
            f"[General]\nColorScheme={name}\nName={'VinX sombre' if dark else 'VinX clair'}\nshadeSortColumn=true\n\n"
            f"[KDE]\ncontrast=4\n\n"
            + sect("Window", window, sunken) + sect("View", view, sunken) + sect("Button", button, sunken)
            + sect("Tooltip", th["surface_glass_strong"][i], window) + sect("Header", window, sunken)
            + sect("Complementary", window, sunken)
            + f"[Colors:Selection]\nBackgroundNormal={rgb(fill)}\nBackgroundAlternate={rgb(fill)}\n{sel}"
              f"DecorationFocus={rgb(fill)}\nDecorationHover={rgb(fill)}\n\n"
            + f"[WM]\nactiveBackground={rgb(window)}\nactiveBlend={rgb(window)}\nactiveForeground={rgb(fg)}\n"
              f"inactiveBackground={rgb(window)}\ninactiveBlend={rgb(window)}\ninactiveForeground={rgb(fg2)}\n")


def main(src, out):
    with open(src, "rb") as f:
        t = tomllib.load(f)
    os.makedirs(out, exist_ok=True)
    for dark, name in ((False, "VinXLight"), (True, "VinXDark")):
        with open(os.path.join(out, name + ".colors"), "w", encoding="utf-8") as f:
            f.write(scheme(t, dark))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
