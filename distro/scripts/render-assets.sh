#!/usr/bin/env bash
# Génère les images PNG du système à partir des sources SVG de branding/.
# Usage : render-assets.sh <dossier includes.chroot> <dossier assets de démarrage>
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
B="$ROOT/branding"
CHROOT="$1"
BOOT="$2"

command -v rsvg-convert >/dev/null || { echo "rsvg-convert manquant (paquet librsvg2-bin)" >&2; exit 1; }
r() { rsvg-convert "$@"; }

mkdir -p "$BOOT"

# Fonds d'écran (paquets de fonds d'écran Plasma)
for w in VinX-Logo:vinx-logo-clair VinX-Logo-Sombre:vinx-logo-sombre VinX-Graphite:vinx-graphite; do
	dir="$CHROOT/usr/share/wallpapers/${w%%:*}/contents"
	src="$B/wallpaper/${w##*:}.svg"
	mkdir -p "$dir/images"
	r -w 3840 -h 2160 "$src" -o "$dir/images/3840x2160.png"
	r -w 1920 -h 1080 "$src" -o "$dir/images/1920x1080.png"
	r -w 400 -h 225 "$src" -o "$dir/screenshot.png"
done

# Logos
mkdir -p "$CHROOT/usr/share/pixmaps" "$CHROOT/usr/share/icons/hicolor/256x256/apps" \
	"$CHROOT/usr/share/plymouth/themes/vinx" "$CHROOT/usr/share/images/vinx" "$CHROOT/etc/calamares/branding/vinx"
r -w 512 "$B/logo/vinx-logo.svg" -o "$CHROOT/usr/share/pixmaps/vinx-logo.png"
r -w 256 -h 256 --keep-aspect-ratio "$B/logo/vinx-logo-gradient.svg" -o "$CHROOT/usr/share/icons/hicolor/256x256/apps/vinx-logo.png"

# Écran de démarrage Plymouth (thème script « vinx »)
PLY="$CHROOT/usr/share/plymouth/themes/vinx"
r -w 200 "$B/logo/vinx-logo.svg" -o "$PLY/logo.png"
r -w 1920 -h 1080 "$B/boot/plymouth-background.svg" -o "$PLY/background.png"
r "$B/boot/plymouth-bar-track.svg" -o "$PLY/bar-track.png"
r "$B/boot/plymouth-bar-fill.svg" -o "$PLY/bar-fill.png"
r "$B/boot/plymouth-entry.svg" -o "$PLY/entry.png"

# Installateur Calamares
CAL="$CHROOT/etc/calamares/branding/vinx"
r -w 160 "$B/logo/vinx-logo-gradient.svg" -o "$CAL/logo.png"
r -w 560 "$B/logo/vinx-logo-gradient.svg" -o "$CAL/welcome.png"

# GRUB du système installé + menus de démarrage du live
r -w 1920 -h 1080 "$B/boot/splash-1920x1080.svg" -o "$CHROOT/usr/share/images/vinx/grub.png"
r -w 1920 -h 1080 "$B/boot/splash-1920x1080.svg" -o "$BOOT/grub-splash.png"
r -w 640 -h 480 "$B/boot/splash-640x480.svg" -o "$BOOT/isolinux-splash.png"
cp "$B/boot/splash-640x480.svg" "$BOOT/isolinux-splash.svg"

# Thème GRUB du système installé (ADR 0071) : polices .pf2 et activation par le crochet 0926.
GT="$CHROOT/usr/share/grub/themes/vinx"
mkdir -p "$GT"
cp "$B/boot/grub-theme/theme.txt" "$GT/theme.txt"
r -w 1920 -h 1080 "$B/boot/grub-theme/background.svg" -o "$GT/background.png"
for p in w c e; do r "$B/boot/grub-theme/select_$p.svg" -o "$GT/select_$p.png"; done

echo "Images générées."
