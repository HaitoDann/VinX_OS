#!/usr/bin/env python3
"""Icônes des dossiers et types de fichiers VinX, style B « Plat VinX » (ADR 0055).

Dossier et feuille pleins, un aplat de couleur par type, pictogramme blanc. Utilisées par le bureau,
Fichiers (Vinx.Controls/FileTypeIcon) et le thème d'icônes « VinX » (gen_icons.py).
Usage : gen_filetypes.py [DOSSIER]   (défaut : ce dossier ; les SVG produits sont versionnés)
"""
import os
import sys

# type → (couleur, pictogramme)
TYPES = {
    "folder": ("#2F6FD0", None),
    "text": ("#6B6E76", "lines"),
    "writer": ("#2B7BE4", "lines"),
    "calc": ("#1E9E57", "grid"),
    "impress": ("#E8590C", "slide"),
    "pdf": ("#E5484D", "pdf"),
    "image": ("#C2255C", "image"),
    "archive": ("#C98A1B", "zip"),
    "audio": ("#7048E8", "note"),
    "video": ("#0B7285", "play"),
    "other": ("#8A8983", None),
}


def lighten(hexc, f):
    r, g, b = (int(hexc[i:i + 2], 16) for i in (1, 3, 5))
    return "#%02X%02X%02X" % tuple(round(c + (255 - c) * f) for c in (r, g, b))


def glyph(kind, cx, cy, s, col="#FFFFFF"):
    h, sw = s / 2, max(1.6, s * 0.09)
    if kind == "lines":
        return "".join(f'<rect x="{cx-h:.1f}" y="{cy-h+i*s*0.27:.1f}" width="{s*0.6 if i == 3 else s:.1f}" height="{sw:.1f}" '
                       f'rx="{sw/2:.1f}" fill="{col}"/>' for i in range(4))
    if kind == "grid":
        return (f'<rect x="{cx-h:.1f}" y="{cy-h:.1f}" width="{s:.1f}" height="{s:.1f}" rx="{s*0.12:.1f}" fill="none" stroke="{col}" stroke-width="{sw:.1f}"/>'
                f'<path d="M{cx-h:.1f} {cy:.1f}H{cx+h:.1f}M{cx:.1f} {cy-h:.1f}V{cy+h:.1f}M{cx-h:.1f} {cy-h/2:.1f}H{cx+h:.1f}" stroke="{col}" stroke-width="{sw:.1f}"/>')
    if kind == "slide":
        return (f'<rect x="{cx-h:.1f}" y="{cy-h*0.8:.1f}" width="{s:.1f}" height="{s*0.7:.1f}" rx="{s*0.1:.1f}" fill="none" stroke="{col}" stroke-width="{sw:.1f}"/>'
                f'<path d="M{cx:.1f} {cy+h*0.6:.1f}V{cy+h:.1f}M{cx-h*0.5:.1f} {cy+h:.1f}H{cx+h*0.5:.1f}" stroke="{col}" stroke-width="{sw:.1f}" stroke-linecap="round"/>'
                f'<rect x="{cx-h*0.55:.1f}" y="{cy-h*0.3:.1f}" width="{s*0.25:.1f}" height="{s*0.25:.1f}" rx="2" fill="{col}"/>')
    if kind == "pdf":
        return (f'<text x="{cx:.1f}" y="{cy+s*0.17:.1f}" text-anchor="middle" font-family="IBM Plex Sans, sans-serif" '
                f'font-weight="700" font-size="{s*0.5:.1f}" fill="{col}">PDF</text>')
    if kind == "image":
        return (f'<rect x="{cx-h:.1f}" y="{cy-h*0.8:.1f}" width="{s:.1f}" height="{s*0.8:.1f}" rx="{s*0.12:.1f}" fill="none" stroke="{col}" stroke-width="{sw:.1f}"/>'
                f'<path d="M{cx-h+2:.1f} {cy+h*0.7:.1f}L{cx-h*0.2:.1f} {cy-h*0.1:.1f}L{cx+h*0.2:.1f} {cy+h*0.35:.1f}L{cx+h*0.5:.1f} {cy+h*0.05:.1f}L{cx+h-2:.1f} {cy+h*0.7:.1f}Z" fill="{col}"/>'
                f'<circle cx="{cx+h*0.45:.1f}" cy="{cy-h*0.4:.1f}" r="{s*0.09:.1f}" fill="{col}"/>')
    if kind == "zip":
        teeth = "".join(f'<rect x="{cx-s*0.12+(s*0.12 if i % 2 else 0):.1f}" y="{cy-h+i*s*0.22:.1f}" width="{s*0.12:.1f}" height="{s*0.12:.1f}" fill="{col}"/>' for i in range(4))
        return teeth + f'<rect x="{cx-s*0.16:.1f}" y="{cy+h*0.4:.1f}" width="{s*0.32:.1f}" height="{s*0.28:.1f}" rx="3" fill="{col}"/>'
    if kind == "note":
        return (f'<path d="M{cx-h*0.2:.1f} {cy+h*0.55:.1f}V{cy-h:.1f}L{cx+h:.1f} {cy-h*1.25:.1f}V{cy+h*0.3:.1f}" fill="none" stroke="{col}" stroke-width="{sw:.1f}" stroke-linejoin="round"/>'
                f'<ellipse cx="{cx-h*0.55:.1f}" cy="{cy+h*0.6:.1f}" rx="{s*0.2:.1f}" ry="{s*0.15:.1f}" fill="{col}"/>'
                f'<ellipse cx="{cx+h*0.65:.1f}" cy="{cy+h*0.35:.1f}" rx="{s*0.2:.1f}" ry="{s*0.15:.1f}" fill="{col}"/>')
    if kind == "play":
        return f'<path d="M{cx-h*0.6:.1f} {cy-h*0.8:.1f}L{cx+h*0.8:.1f} {cy:.1f}L{cx-h*0.6:.1f} {cy+h*0.8:.1f}Z" fill="{col}" stroke="{col}" stroke-width="2" stroke-linejoin="round"/>'
    return ""


def svg(kind):
    color, picto = TYPES[kind]
    head = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
    if kind == "folder":
        body = (f'<path d="M6 17a6 6 0 0 1 6-6h12l5 5h23a6 6 0 0 1 6 6v26a6 6 0 0 1-6 6H12a6 6 0 0 1-6-6z" fill="{color}"/>'
                f'<path d="M6 24a6 6 0 0 1 6-6h40a6 6 0 0 1 6 6v24a6 6 0 0 1-6 6H12a6 6 0 0 1-6-6z" fill="{lighten(color, .18)}"/>')
    else:
        body = (f'<path d="M15 5h24l14 14v34a6 6 0 0 1-6 6H15a6 6 0 0 1-6-6V11a6 6 0 0 1 6-6z" fill="{color}"/>'
                f'<path d="M39 5v10a4 4 0 0 0 4 4h10z" fill="{lighten(color, .35)}"/>' + glyph(picto, 30, 38, 18))
    return head + body + "</svg>\n"


def main(out):
    os.makedirs(out, exist_ok=True)
    for kind in TYPES:
        with open(os.path.join(out, kind + ".svg"), "w", encoding="utf-8") as f:
            f.write(svg(kind))
    print(f"{len(TYPES)} icônes de types de fichiers dans {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
