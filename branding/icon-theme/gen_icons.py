#!/usr/bin/env python3
"""Génère le thème d'icônes « VinX » (freedesktop) à partir des pictogrammes de branding/icons.

Style (ADR 0018) : tuile neutre arrondie, pictogramme à l'encre au trait, un point de couleur.
Les applications tierces gardent leur logo officiel (hérité de Breeze / hicolor).

Usage : gen_icons.py DOSSIER_SORTIE
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GLYPHS = os.path.join(HERE, "..", "icons")

# Applications : tuile pleine colorée (ADR 0046). Emplacements et types de fichiers : tuile neutre (ADR 0018).
TILE = "#E3E1DB"
TILE_LINE = "#CFCCC4"
INK = "#141414"

# nom d'icône → (pictogramme, couleur du point, contexte). Pas d'icône VinX pour les applications
# tierces (Firefox, LibreOffice, Thunderbird…) : leur logo officiel est conservé (thème hérité).
ICONS = {
    # Applications VinX et outils système
    "org.vinx.files": ("folder", "#2F6FD0", "apps"),
    "system-file-manager": ("folder", "#2F6FD0", "apps"),
    "org.vinx.store": ("bag", "#10DD8C", "apps"),
    "org.vinx.settings": ("sliders", "#8A8983", "apps"),
    "systemsettings": ("sliders", "#8A8983", "apps"),
    "preferences-system": ("sliders", "#8A8983", "apps"),
    "org.vinx.welcome": ("info", "#10DD8C", "apps"),
    "vinx-logo": ("info", "#10DD8C", "apps"),
    "org.vinx.monitor": ("chip", "#0B7285", "apps"),
    "org.vinx.images": ("image", "#E8590C", "apps"),
    "org.vinx.installer": ("archive", "#D4A13C", "apps"),
    "org.vinx.studio": ("grid", "#10DD8C", "apps"),
    "org.vinx.pdf": ("doc", "#E5484D", "apps"),
    "org.vinx.calculator": ("calculator", "#E8590C", "apps"),
    "org.vinx.screenshot": ("fullscreen", "#C2255C", "apps"),
    "utilities-terminal": ("terminal", INK, "apps"),
    "org.kde.konsole": ("terminal", INK, "apps"),
    "help-browser": ("info", "#8A8983", "apps"),
    "preferences-desktop-notification": ("bell", "#8A8983", "apps"),
    "org.vinx.updates": ("update", "#10DD8C", "apps"),
    "system-software-update": ("update", "#10DD8C", "apps"),
    # Utilitaires KDE et Debian installés par défaut (ADR 0043) : tuile VinX plutôt que le style Breeze.
    # Les logiciels tiers à marque forte (Firefox, Thunderbird, LibreOffice, VLC) gardent leur logo.
    "ark": ("archive", "#D4A13C", "apps"),
    "org.kde.ark": ("archive", "#D4A13C", "apps"),
    "accessories-calculator": ("calculator", "#E8590C", "apps"),
    "org.kde.kcalc": ("calculator", "#E8590C", "apps"),
    "okular": ("doc", "#E5484D", "apps"),
    "org.kde.okular": ("doc", "#E5484D", "apps"),
    "timeshift": ("history", "#0B7285", "apps"),
    "install-debian": ("install", "#10DD8C", "apps"),
    "calamares": ("install", "#10DD8C", "apps"),
    "system-installer": ("install", "#10DD8C", "apps"),
    "printer": ("printer", "#2F6FD0", "apps"),
    "preferences-devices-printer": ("printer", "#2F6FD0", "apps"),
    "org.kde.kwalletmanager": ("lock", "#8A8983", "apps"),
    "kwalletmanager": ("lock", "#8A8983", "apps"),
    "org.kde.skanlite": ("scanner", "#2F6FD0", "apps"),
    "skanlite": ("scanner", "#2F6FD0", "apps"),
    "org.gnome.SimpleScan": ("scanner", "#2F6FD0", "apps"),
    "simple-scan": ("scanner", "#2F6FD0", "apps"),
    # Emplacements
    "folder": ("folder", None, "places"),
    "inode-directory": ("folder", None, "mimetypes"),
    "user-home": ("home", "#10DD8C", "places"),
    "user-desktop": ("grid", None, "places"),
    "folder-documents": ("doc", "#2F6FD0", "places"),
    "folder-download": ("download", "#10DD8C", "places"),
    "folder-downloads": ("download", "#10DD8C", "places"),
    "folder-pictures": ("image", "#E8590C", "places"),
    "folder-images": ("image", "#E8590C", "places"),
    "folder-music": ("music", "#C2255C", "places"),
    "folder-videos": ("video", "#C2255C", "places"),
    "folder-templates": ("note", None, "places"),
    "folder-publicshare": ("globe", None, "places"),
    "folder-remote": ("globe", "#0B7285", "places"),
    "network-workgroup": ("globe", "#0B7285", "places"),
    "user-trash": ("trash", None, "places"),
    "user-trash-full": ("trash", "#E5484D", "places"),
    "drive-harddisk": ("drive", None, "devices"),
    "drive-removable-media": ("drive", "#2F6FD0", "devices"),
    "drive-removable-media-usb": ("drive", "#2F6FD0", "devices"),
    "media-removable": ("drive", "#2F6FD0", "devices"),
    # Types de fichiers
    "text-x-generic": ("note", None, "mimetypes"),
    "text-plain": ("note", None, "mimetypes"),
    "application-pdf": ("doc", "#E5484D", "mimetypes"),
    "image-x-generic": ("image", "#E8590C", "mimetypes"),
    "audio-x-generic": ("music", "#C2255C", "mimetypes"),
    "video-x-generic": ("video", "#C2255C", "mimetypes"),
    "application-x-executable": ("terminal", INK, "mimetypes"),
    "text-x-script": ("terminal", INK, "mimetypes"),
    "application-x-shellscript": ("terminal", INK, "mimetypes"),
    "package-x-generic": ("bag", "#D4A13C", "mimetypes"),
    "application-zip": ("bag", "#D4A13C", "mimetypes"),
    "application-x-compressed-tar": ("bag", "#D4A13C", "mimetypes"),
    "application-vnd.oasis.opendocument.text": ("doc", "#2F6FD0", "mimetypes"),
    "application-vnd.openxmlformats-officedocument.wordprocessingml.document": ("doc", "#2F6FD0", "mimetypes"),
    "x-office-document": ("doc", "#2F6FD0", "mimetypes"),
    "application-vnd.oasis.opendocument.spreadsheet": ("table", "#10DD8C", "mimetypes"),
    "application-vnd.openxmlformats-officedocument.spreadsheetml.sheet": ("table", "#10DD8C", "mimetypes"),
    "x-office-spreadsheet": ("table", "#10DD8C", "mimetypes"),
    "application-vnd.oasis.opendocument.presentation": ("image", "#E8590C", "mimetypes"),
    "x-office-presentation": ("image", "#E8590C", "mimetypes"),
    "text-html": ("globe", "#E8590C", "mimetypes"),
    "application-x-generic": ("doc", None, "mimetypes"),
    "unknown": ("doc", None, "mimetypes"),
}


def glyph_body(name):
    """Contenu (éléments) d'un pictogramme 24 × 24 au trait."""
    with open(os.path.join(GLYPHS, name + ".svg"), encoding="utf-8") as f:
        svg = f.read()
    return re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", svg, flags=re.S)


ART = os.path.join(HERE, "..", "appicons")
# Dessins complets (ADR 0046) : Fichiers, Paramètres, Store.
ART_FOR = {"org.vinx.files": "files", "system-file-manager": "files", "org.vinx.store": "store",
           "org.vinx.settings": "settings", "systemsettings": "settings", "preferences-system": "settings",
           # Édition Céramique (ADR 0066) : dessins complets, sans tuile.
           "org.vinx.updates": "updates", "system-software-update": "updates",
           "org.vinx.calculator": "calculator", "accessories-calculator": "calculator", "org.kde.kcalc": "calculator",
           "org.vinx.screenshot": "screenshot", "org.vinx.monitor": "monitor", "org.vinx.pdf": "pdfviewer",
           "okular": "pdfviewer", "org.kde.okular": "pdfviewer",
           "utilities-terminal": "terminal", "org.kde.konsole": "terminal",
           "org.vinx.welcome": "welcome", "vinx-logo": "welcome",
           # Maquette du 13/12/2026 : Images (photos) et Installeur de paquets (colis), sans tuile.
           "org.vinx.images": "images", "org.vinx.installer": "installer",
           # VinX Studio (ADR 0084).
           "org.vinx.studio": "studio",
           # Corbeille VinX (ADR 0083, style flat) : même dessin vide ou pleine.
           "user-trash": "trash", "user-trash-full": "trash"}


def _mix(hexc, f):
    """Éclaircit une couleur (f > 1) vers le blanc."""
    r, g, b = (int(hexc[i:i + 2], 16) for i in (1, 3, 5))
    t = min(1.0, f - 1.0)
    return "#%02X%02X%02X" % tuple(round(c + (255 - c) * t) for c in (r, g, b))


def app_svg(glyph, tint):
    """Tuile pleine en dégradé, pictogramme blanc (encre sur les couleurs claires), sans bordure."""
    r, g, b = (int(tint[i:i + 2], 16) / 255 for i in (1, 3, 5))
    light = 0.299 * r + 0.587 * g + 0.114 * b > 0.62
    ink = "#06130D" if light else ("#10DD8C" if max(r, g, b) < 0.12 else "#FFFFFF")
    top = _mix(tint, 1.12 if light else 1.35)
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" '
            f'x2=".35" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{tint}"/>'
            '</linearGradient></defs><rect x="4" y="4" width="56" height="56" rx="14" fill="url(#g)"/>'
            f'<g transform="translate(15.5 15.5) scale(1.375)" fill="none" stroke="{ink}" stroke-width="1.8" '
            f'stroke-linecap="round" stroke-linejoin="round" color="{ink}">{glyph_body(glyph)}</g></svg>')


def place_svg(glyph, color, ctx):
    """Emplacements et appareils (ADR 0065) : formes pleines comme les types de fichiers.
    Dossiers : dossier bleu VinX, pictogramme blanc ; appareils et corbeille : tuile pleine grise."""
    g = glyph_body(glyph) if glyph != "folder" else ""
    if ctx == "places" and glyph not in ("trash", "home", "grid"):
        body = ('<path d="M6 16a5 5 0 0 1 5-5h13l5 5h24a5 5 0 0 1 5 5v28a5 5 0 0 1-5 5H11a5 5 0 0 1-5-5z" fill="#2F6FD0"/>'
                '<path d="M6 22a5 5 0 0 1 5-5h42a5 5 0 0 1 5 5v27a5 5 0 0 1-5 5H11a5 5 0 0 1-5-5z" fill="#5489D8"/>')
        mark = (f'<g transform="translate(22 25) scale(0.83)" fill="none" stroke="#FFFFFF" stroke-width="2" '
                f'stroke-linecap="round" stroke-linejoin="round" color="#FFFFFF">{g}</g>') if g else ""
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">{body}{mark}</svg>'
    fill = {"trash": "#6B7280", "home": "#10B981", "grid": "#4F86DB"}.get(glyph, color or "#6B7280")
    if ctx == "devices":
        fill = color or "#6B7280"
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
            f'<rect x="6" y="6" width="52" height="52" rx="14" fill="{fill}"/>'
            f'<g transform="translate(17 17) scale(1.25)" fill="none" stroke="#FFFFFF" stroke-width="1.8" '
            f'stroke-linecap="round" stroke-linejoin="round" color="#FFFFFF">{g}</g></svg>')


def icon_svg(glyph, dot):
    parts = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">',
        f'<rect x="4.5" y="4.5" width="55" height="55" rx="13.5" fill="{TILE}" stroke="{TILE_LINE}"/>',
        f'<g transform="translate(17 17) scale(1.25)" fill="none" stroke="{INK}" stroke-width="1.7" '
        f'stroke-linecap="round" stroke-linejoin="round" color="{INK}">{glyph_body(glyph)}</g>',
    ]
    if dot:
        parts.append(f'<circle cx="49" cy="15" r="4.6" fill="{dot}"/>')
    parts.append("</svg>")
    return "".join(parts)


INDEX = """[Icon Theme]
Name=VinX
Comment=Icônes de VinX OS : tuile neutre, pictogramme au trait, point de couleur
Inherits=breeze,hicolor
Directories=scalable/apps,scalable/places,scalable/mimetypes,scalable/devices,symbolic/actions,symbolic/status

[scalable/apps]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=Applications

[scalable/places]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=Places

[scalable/mimetypes]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=MimeTypes

[scalable/devices]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=Devices

[symbolic/actions]
Size=24
MinSize=16
MaxSize=32
Type=Scalable
Context=Actions

[symbolic/status]
Size=24
MinSize=16
MaxSize=32
Type=Scalable
Context=Status
"""

# Symboles système « VinX Trait » (ADR 0077, variante B) : les pictogrammes de branding/icons
# (trait 1,8 px, extrémités rondes) sous les noms freedesktop, pour les applications Qt/KDE,
# la zone de notification et les dialogues. Couleur du schéma (ColorScheme-Text) : suit clair/sombre.
# Limités à 16-32 px ; au-delà, et pour les noms « -symbolic » de GTK, Breeze reste en relais.
SYMBOLS = {
    "actions": {
        "edit-find": "search", "system-search": "search", "edit-delete": "trash", "list-add": "plus",
        "list-remove": "minus", "window-close": "close", "dialog-close": "close", "dialog-ok": "check",
        "dialog-ok-apply": "check", "configure": "sliders", "go-home": "home", "go-previous": "chevron-l",
        "go-next": "chevron-r", "go-up": "arrow-up", "download": "download", "view-refresh": "restart",
        "system-lock-screen": "lock", "system-log-out": "logout", "system-shutdown": "power",
        "system-reboot": "restart", "document-print": "printer", "folder-new": "folder-plus",
        "view-visible": "eye", "view-list-details": "list", "view-list-icons": "grid", "view-grid": "grid",
        "media-playback-start": "play", "media-playback-pause": "pause", "media-skip-backward": "skip-back",
        "media-skip-forward": "skip-forward", "view-fullscreen": "fullscreen", "document-open-recent": "history",
        "mail-message": "mail", "help-about": "info", "edit-clear-history": "history", "document-new": "doc",
        "document-open": "folder", "view-calendar": "calendar", "zoom-fit-best": "expand",
    },
    "status": {
        "audio-volume-high": "volume", "audio-volume-medium": "volume", "audio-volume-low": "volume",
        "audio-volume-muted": "volume-off", "network-wireless": "wifi", "network-wireless-signal-excellent": "wifi",
        "network-wireless-signal-good": "wifi-3", "network-wireless-signal-ok": "wifi-2",
        "network-wireless-signal-weak": "wifi-1", "network-wireless-signal-none": "wifi-1",
        "network-wireless-disconnected": "wifi-off", "network-wireless-offline": "wifi-off",
        "bluetooth-active": "bluetooth", "bluetooth-online": "bluetooth", "battery-good": "battery",
        "battery-full": "battery", "battery-100": "battery", "notifications": "bell",
        "notifications-disabled": "bell-off", "dialog-information": "info", "security-high": "shield",
        "airplane-mode": "plane", "display-brightness": "brightness", "weather-clear-night": "moon",
        "weather-clear": "sun", "update-none": "update", "user-identity": "user",
    },
}


def symbol_svg(glyph):
    body = glyph_body(glyph).replace("currentColor", "#141414")
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
            '<style id="current-color-scheme">.ColorScheme-Text{color:#141414}</style>'
            '<g class="ColorScheme-Text" fill="none" stroke="currentColor" stroke-width="1.8" '
            'stroke-linecap="round" stroke-linejoin="round">'
            + body.replace("#141414", "currentColor") + "</g></svg>")


FILETYPES = os.path.join(HERE, "..", "filetypes")
# Dossiers et types de fichiers : icônes « Plat VinX » (ADR 0055, branding/filetypes).
FILETYPE_ICONS = {
    # Dossiers : pastels par type (ADR 0078, branding/filetypes/gen_filetypes.py).
    # Dossiers personnels : une couleur et un repère blanc par dossier (ADR 0070).
    "places": {"folder": "folder", "inode-directory": "folder", "user-desktop": "folder-desktop", "folder-desktop": "folder-desktop",
               "folder-documents": "folder-documents", "folder-download": "folder-downloads",
               "folder-downloads": "folder-downloads", "folder-pictures": "folder-images",
               "folder-images": "folder-images", "folder-music": "folder-music", "folder-videos": "folder-videos"},
    "mimetypes": {
        "inode-directory": "folder", "text-plain": "text", "text-x-generic": "text",
        "application-vnd.oasis.opendocument.text": "writer", "x-office-document": "writer",
        "application-vnd.openxmlformats-officedocument.wordprocessingml.document": "writer", "application-msword": "writer",
        "application-vnd.oasis.opendocument.spreadsheet": "calc", "x-office-spreadsheet": "calc", "text-csv": "calc",
        "application-vnd.openxmlformats-officedocument.spreadsheetml.sheet": "calc", "application-vnd.ms-excel": "calc",
        "application-vnd.oasis.opendocument.presentation": "impress", "x-office-presentation": "impress",
        "application-vnd.openxmlformats-officedocument.presentationml.presentation": "impress",
        "application-vnd.ms-powerpoint": "impress",
        "application-pdf": "pdf",
        "image-x-generic": "image", "image-jpeg": "image", "image-png": "image", "image-webp": "image", "image-gif": "image",
        "application-zip": "archive", "application-x-tar": "archive", "application-x-compressed-tar": "archive",
        "application-x-xz-compressed-tar": "archive", "application-x-7z-compressed": "archive", "application-x-archive": "archive",
        "audio-x-generic": "audio", "audio-mpeg": "audio", "audio-x-vorbis+ogg": "audio", "audio-flac": "audio",
        "video-x-generic": "video", "video-mp4": "video", "video-x-matroska": "video", "video-webm": "video",
        "application-x-generic": "other", "unknown": "other", "application-octet-stream": "other",
        "text-x-script": "code-shell", "application-x-shellscript": "code-shell", "text-x-python": "code-python",
        "text-x-python3": "code-python", "application-javascript": "code-javascript", "text-javascript": "code-javascript",
        "application-x-typescript": "code-typescript", "text-x-typescript": "code-typescript",
        "application-json": "code-json", "application-xml": "code", "text-html": "code-html", "text-css": "code-css",
        "text-x-csrc": "code-c", "text-x-chdr": "code-c", "text-x-c++src": "code-cpp", "text-x-c++hdr": "code-cpp",
        "text-x-rust": "code-rust", "text-x-go": "code-go", "text-x-java": "code-java", "text-x-qml": "code-qml",
        "text-markdown": "code-markdown", "application-x-php": "code-php", "application-sql": "code-sql", "text-x-sql": "code-sql",
        "application-vnd.debian.binary-package": "deb", "application-x-deb": "deb",
    },
}


def main(out):
    for ctx in ("apps", "places", "mimetypes", "devices"):
        os.makedirs(os.path.join(out, "scalable", ctx), exist_ok=True)
    with open(os.path.join(out, "index.theme"), "w", encoding="utf-8") as f:
        f.write(INDEX)
    for name, (glyph, dot, ctx) in ICONS.items():
        if name in ART_FOR:
            with open(os.path.join(ART, ART_FOR[name] + ".svg"), encoding="utf-8") as f:
                svg = f.read()
        elif ctx == "apps" and dot:
            svg = app_svg(glyph, dot)
        elif ctx in ("places", "devices"):
            svg = place_svg(glyph, dot, ctx)
        else:
            svg = icon_svg(glyph, dot)
        with open(os.path.join(out, "scalable", ctx, name + ".svg"), "w", encoding="utf-8") as f:
            f.write(svg)
    n = 0
    for ctx, names in FILETYPE_ICONS.items():
        for name, kind in names.items():
            with open(os.path.join(FILETYPES, kind + ".svg"), encoding="utf-8") as f:
                svg = f.read()
            with open(os.path.join(out, "scalable", ctx, name + ".svg"), "w", encoding="utf-8") as f:
                f.write(svg)
            n += 1
    for ctx, names in SYMBOLS.items():
        os.makedirs(os.path.join(out, "symbolic", ctx), exist_ok=True)
        for name, glyph in names.items():
            with open(os.path.join(out, "symbolic", ctx, name + ".svg"), "w", encoding="utf-8") as f:
                f.write(symbol_svg(glyph))
            n += 1
    print(f"{len(ICONS) + n} icônes générées dans {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "VinX")
