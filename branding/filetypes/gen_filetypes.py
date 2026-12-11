#!/usr/bin/env python3
"""Icônes des dossiers et types de fichiers VinX, format « bandeau » (édition Céramique, ADR 0066).

Une même feuille céramique pour tous les fichiers ; le bas de la feuille est teinté de la couleur du
type (bandeau), avec le pictogramme en blanc, et le sigle (TXT, PDF, MP3…) au-dessus, en couleur.
Dossiers « pastels par type » (ADR 0078, variante E) : dossier ordinaire gris VinX doux, dossiers
personnels teintés d'un pastel avec leur symbole dans la couleur du type.
Utilisées par le bureau, Fichiers (Vinx.Controls/FileTypeIcon) et le thème d'icônes « VinX » (gen_icons.py).
Usage : gen_filetypes.py [DOSSIER]   (défaut : ce dossier ; les SVG produits sont versionnés)
"""
import os
import sys

# type → (couleur, sigle, pictogramme au trait sur une grille de 24)
TYPES = {
    "text": ("#6B7280", "TXT", '<path d="M6 7h12M6 12h12M6 17h8"/>'),
    "writer": ("#2B7BE4", "DOC", '<path d="M6 6h12M6 10.5h12M6 15h12M6 19.5h7"/>'),
    "calc": ("#1E9E57", "XLS", '<rect x="4" y="5" width="16" height="14" rx="1.5"/><path d="M4 10h16M4 14.5h16M10 5v14"/>'),
    "impress": ("#F2711C", "PPT", '<rect x="4" y="5" width="16" height="11" rx="1.5"/><path d="M12 16v3M8 20h8"/>'),
    "pdf": ("#E5484D", "PDF", '<path d="M7 5h7l4 4v10H7z"/><path d="M9.5 15.5c2-1 3.5-3.5 3.5-5.2 0-1.3-1.4-1.3-1.4 0 0 2.6 2.6 4.8 3.9 4.8s.4-1.3-6 .4"/>'),
    "image": ("#E64980", "JPG", '<rect x="4" y="5" width="16" height="14" rx="2"/><path d="M4 16l5-5 4 4 2-2 5 5"/><circle cx="15.5" cy="9.5" r="1.4"/>'),
    "audio": ("#7048E8", "MP3", '<path d="M9 18V6l10-2v12"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="16" r="2.5"/>'),
    "video": ("#0B7285", "MP4", '<rect x="3" y="6" width="13" height="12" rx="2"/><path d="M16 10l5-3v10l-5-3z"/>'),
    "archive": ("#C99A2E", "ZIP", '<path d="M12 3v3M12 8v2M12 12v2"/><rect x="9.5" y="15" width="5" height="5" rx="1"/>'),
    "code": ("#3B4A5C", "CODE", '<path d="M9 7l-5 5 5 5M15 7l5 5-5 5"/>'),
    # Rouge du logo Debian.
    "deb": ("#D70A53", "DEB", '<path d="M4 9l8-4 8 4-8 4z"/><path d="M4 9v7l8 4 8-4V9M12 13v7"/>'),
    "other": ("#8A8983", "", '<circle cx="12" cy="12" r="1.2"/><circle cx="7" cy="12" r="1.2"/><circle cx="17" cy="12" r="1.2"/>'),
}

PAGE = "M17 5h21l13 13v37a4 4 0 0 1-4 4H17a4 4 0 0 1-4-4V9a4 4 0 0 1 4-4z"
BAND = "M13 38h38v17a4 4 0 0 1-4 4H17a4 4 0 0 1-4-4z"   # bas de la feuille (sans clipPath : Qt SVG)


def lighten(hexc, f):
    r, g, b = (int(hexc[i:i + 2], 16) for i in (1, 3, 5))
    return "#%02X%02X%02X" % tuple(round(c + (255 - c) * f) for c in (r, g, b))


def svg(kind):
    color, label, glyph = TYPES[kind]
    glyph = glyph.replace("<path", '<path stroke="#FFFFFF"').replace("<rect", '<rect stroke="#FFFFFF"').replace(
        "<circle", '<circle stroke="#FFFFFF"')
    text = (f'<text x="32" y="33" font-family="IBM Plex Sans, sans-serif" font-size="7" font-weight="700" '
            f'fill="{color}" text-anchor="middle" letter-spacing=".6">{label}</text>') if label else ""
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
        '<defs>'
        '<linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#E9E7E1"/></linearGradient>'
        f'<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{lighten(color, .25)}"/><stop offset="1" stop-color="{color}"/></linearGradient>'
        '</defs>'
        # ombre douce sous la feuille (sans filtre, rendu identique partout)
        '<path d="M18 7h21l13 13v37a4 4 0 0 1-4 4H18a4 4 0 0 1-4-4V11a4 4 0 0 1 4-4z" fill="#000000" opacity=".10"/>'
        f'<path d="{PAGE}" fill="url(#p)"/>'
        f'<path d="{PAGE}" fill="none" stroke="#D9D7D0" stroke-width=".8"/>'
        '<path d="M38 5v9a4 4 0 0 0 4 4h9z" fill="#E2E0DA"/>'
        f'<path d="{BAND}" fill="url(#b)"/>'
        f'{text}'
        '<g transform="translate(32 48.5) scale(.42) translate(-12 -12)" fill="none" stroke-linecap="round" '
        f'stroke-linejoin="round" stroke-width="2.2">{glyph}</g>'
        '</svg>'
    )


# dossier → (corps, onglet, couleur du symbole, symbole au trait sur une grille de 24 ou "")
FOLDERS = {
    "folder": ("#D3F3E2", "#A9E7C8", "", ""),   # vert VinX pastel (ADR 0079)
    "folder-desktop": ("#E3E8E6", "#CDD5D2", "#5F6B66", '<rect x="5" y="6" width="14" height="10" rx="2"/><path d="M9 19h6"/>'),
    "folder-documents": ("#D6E4FA", "#B9D0F5", "#2F6FD0", '<path d="M7 8h10M7 12h10M7 16h6"/>'),
    "folder-images": ("#FCE0D2", "#F8C6AE", "#E8590C", '<path d="M5 17l5-6 4 4 2-2 3 4z" fill="#E8590C"/><circle cx="15.5" cy="8.5" r="1.6"/>'),
    "folder-music": ("#FBEDC6", "#F5DC94", "#C98A06", '<path d="M10 17V7l8-2v10"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="15" r="2"/>'),
    "folder-downloads": ("#CDEBEE", "#A8D8DE", "#0B7285", '<path d="M12 5v10M8 11l4 4 4-4M6 19h12"/>'),
    "folder-videos": ("#F7D6E2", "#EFB6CB", "#C2255C", '<path d="M9 7l8 5-8 5z" fill="#C2255C"/>'),
}


# Fichiers de code (ADR 0079, variante C) : lignes de code aux couleurs du langage, petit logo
# du langage (dessin VinX simplifié, carré de 36), extension en pastille.
CODE_LANGS = {
    'python': ('#3776AB', '.py', '<path d="M18 0c-6 0-6 3-6 5v4h7v2H7c-4 0-7 3-7 8s3 8 7 8h3v-5c0-3 2-5 5-5h8c3 0 5-2 5-5V5c0-3-3-5-10-5z" fill="#3776AB"/><circle cx="14" cy="4" r="1.6" fill="#fff"/><path d="M18 36c6 0 6-3 6-5v-4h-7v-2h12c4 0 7-3 7-8s-3-8-7-8h-3v5c0 3-2 5-5 5h-8c-3 0-5 2-5 5v7c0 3 3 5 10 5z" fill="#FFD43B"/><circle cx="22" cy="32" r="1.6" fill="#fff"/>'),
    'javascript': ('#C9A800', '.js', '<rect width="36" height="36" rx="5" fill="#F7DF1E"/><text x="30" y="31" text-anchor="end" font-family="IBM Plex Sans" font-weight="700" font-size="15" fill="#1E1E1E">JS</text>'),
    'typescript': ('#3178C6', '.ts', '<rect width="36" height="36" rx="5" fill="#3178C6"/><text x="31" y="31" text-anchor="end" font-family="IBM Plex Sans" font-weight="700" font-size="15" fill="#fff">TS</text>'),
    'rust': ('#B7410E', '.rs', '<circle cx="18" cy="18" r="16" fill="none" stroke="#B7410E" stroke-width="4" stroke-dasharray="3 2.3"/><circle cx="18" cy="18" r="12" fill="#B7410E"/><text x="18" y="24" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="16" fill="#fff">R</text>'),
    'c': ('#5C6BC0', '.c', '<path d="M18 1l15 8.5v17L18 35 3 26.5v-17z" fill="#5C6BC0"/><text x="18" y="24" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="16" fill="#fff">C</text>'),
    'cpp': ('#00599C', '.cpp', '<path d="M18 1l15 8.5v17L18 35 3 26.5v-17z" fill="#00599C"/><text x="18" y="23" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="11" fill="#fff">C++</text>'),
    'go': ('#00ADD8', '.go', '<text x="18" y="25" text-anchor="middle" font-family="IBM Plex Sans" font-style="italic" font-weight="700" font-size="20" fill="#00ADD8">GO</text><path d="M0 12h6M2 17h5M0 22h5" stroke="#00ADD8" stroke-width="2" stroke-linecap="round"/>'),
    'java': ('#E76F00', '.java', '<path d="M8 18h18v8a8 8 0 0 1-8 8h-2a8 8 0 0 1-8-8z" fill="#E76F00"/><path d="M26 20h2a4 4 0 0 1 0 8h-3" fill="none" stroke="#E76F00" stroke-width="2.4"/><path d="M14 4c-2 3 2 4 0 8M20 2c-2 4 3 5 0 10" fill="none" stroke="#5382A1" stroke-width="2" stroke-linecap="round"/>'),
    'html': ('#E34F26', '.html', '<path d="M2 0h32l-3 31-13 5-13-5z" fill="#E34F26"/><text x="18" y="24" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="14" fill="#fff">5</text>'),
    'css': ('#663399', '.css', '<path d="M2 0h32l-3 31-13 5-13-5z" fill="#663399"/><text x="18" y="24" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="14" fill="#fff">3</text>'),
    'shell': ('#2B3E37', '.sh', '<rect width="36" height="36" rx="6" fill="#1A1F1D"/><path d="M8 12l6 6-6 6" fill="none" stroke="#10DD8C" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/><path d="M17 26h11" stroke="#fff" stroke-width="3" stroke-linecap="round"/>'),
    'qml': ('#2FA83E', '.qml', '<path d="M4 0h28l4 4v28l-4 4H4l-4-4V4z" fill="#41CD52"/><text x="18" y="23" text-anchor="middle" font-family="IBM Plex Sans" font-weight="700" font-size="12" fill="#fff">QML</text>'),
    'json': ('#C27C0E', '.json', '<text x="18" y="27" text-anchor="middle" font-family="IBM Plex Mono" font-weight="700" font-size="22" fill="#F5A623">{ }</text>'),
    'markdown': ('#1F2937', '.md', '<rect x="0" y="6" width="36" height="24" rx="4" fill="none" stroke="#1F2937" stroke-width="2.4"/><path d="M6 24V12l5 6 5-6v12M23 12v10M19 19l4 4 4-4" fill="none" stroke="#1F2937" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/>'),
    'php': ('#777BB4', '.php', '<ellipse cx="18" cy="18" rx="18" ry="11" fill="#777BB4"/><text x="18" y="22.5" text-anchor="middle" font-family="IBM Plex Sans" font-style="italic" font-weight="700" font-size="12" fill="#fff">php</text>'),
    'sql': ('#E38C00', '.sql', '<ellipse cx="18" cy="7" rx="13" ry="5" fill="#F29111"/><path d="M5 7v20c0 3 6 5 13 5s13-2 13-5V7c0 3-6 5-13 5S5 10 5 7z" fill="#E38C00"/><path d="M5 17c0 3 6 5 13 5s13-2 13-5" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="1.6"/>'),
}


def code_svg(kind):
    color, ext, logo = CODE_LANGS[kind]
    lines = "".join(f'<rect x="{13}" y="{12 + i * 5}" width="{w}" height="2.4" rx="1.2" fill="{c}"/>'
                    for i, (w, c) in enumerate([(12, color), (22, "#C6CDCA"), (16, "#C6CDCA"), (20, color), (10, "#C6CDCA")]))
    size = 6.5 if len(ext) <= 4 else 5.6
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><g transform="translate(5 0)">'
            '<path d="M7 4h30l14 14v41a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V8a4 4 0 0 1 4-4z" fill="#000000" opacity=".08" transform="translate(0 1)"/>'
            '<path d="M6 2h30l14 14v42a4 4 0 0 1-4 4H6a4 4 0 0 1-4-4V6a4 4 0 0 1 4-4z" fill="#FFFFFF" stroke="#D5DCD9"/>'
            '<path d="M36 2v10a4 4 0 0 0 4 4h10" fill="#EEF2F0" stroke="#D5DCD9"/>'
            + lines.replace('x="13"', 'x="8"') +
            f'<g transform="translate(6 36) scale(.56)">{logo}</g>'
            f'<rect x="27" y="47" width="21" height="11" rx="5.5" fill="{color}"/>'
            f'<text x="37.5" y="54.8" text-anchor="middle" font-family="IBM Plex Mono, monospace" font-size="{size}" font-weight="700" fill="#FFFFFF">{ext}</text>'
            '</g></svg>')


def folder_svg(kind):
    body, tab, color, glyph = FOLDERS[kind]
    sym = (f'<g transform="translate(32 38) scale(1.05) translate(-12 -12)" fill="none" stroke="{color}" '
           f'stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">{glyph}</g>') if glyph else ""
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
            f'<path d="M5 17a6 6 0 0 1 6-6h12l5 5h25a6 6 0 0 1 6 6v3H5z" fill="{tab}"/>'
            '<path d="M5 25a6 6 0 0 1 6-6h42a6 6 0 0 1 6 6v22a7 7 0 0 1-7 7H12a7 7 0 0 1-7-7z" fill="#000000" opacity=".06" transform="translate(0 1.5)"/>'
            f'<path d="M5 25a6 6 0 0 1 6-6h42a6 6 0 0 1 6 6v22a7 7 0 0 1-7 7H12a7 7 0 0 1-7-7z" fill="{body}"/>'
            '<path d="M11 20.5h42" stroke="#FFFFFF" stroke-opacity=".7" stroke-width="1.2" stroke-linecap="round"/>'
            f'{sym}</svg>')


def main(out):
    for kind in CODE_LANGS:
        with open(os.path.join(out, "code-" + kind + ".svg"), "w", encoding="utf-8") as f:
            f.write(code_svg(kind))
    for kind in FOLDERS:
        with open(os.path.join(out, kind + ".svg"), "w", encoding="utf-8") as f:
            f.write(folder_svg(kind))
    for kind in TYPES:
        with open(os.path.join(out, kind + ".svg"), "w", encoding="utf-8") as f:
            f.write(svg(kind))
    print(f"{len(TYPES) + len(FOLDERS) + len(CODE_LANGS)} icônes de fichiers et de dossiers générées dans {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
