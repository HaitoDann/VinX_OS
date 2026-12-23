#!/bin/sh
# Test de fumée : chaque page des Paramètres et chaque application VinX s'ouvre hors écran sans
# erreur QML (TypeError, ReferenceError, boucle de liaison, affectation invalide…).
# Usage : apps-smoke.sh DOSSIER_DE_BUILD   (préférences isolées, langue française)
#         apps-smoke.sh --installed         programmes de /usr/bin (CI, après installation du paquet,
#         dossier de compilation encore présent : le cas de vinx-dev où Paramètres ne démarrait plus,
#         « Vinx.Shell is ambiguous », 17/12/2026)
set -u
B=$1
# Chemin d'un programme : dans le dossier de compilation, ou installé.
exe() { if [ "$B" = --installed ]; then echo "/usr/bin/$(basename "$1")"; else echo "$B/$1"; fi; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export XDG_CONFIG_HOME="$T/config" XDG_STATE_HOME="$T/state" XDG_DATA_HOME="$T/data" QT_QPA_PLATFORM=offscreen LANG=C.UTF-8 VINX_TASKS_BACKEND=preview
mkdir -p "$XDG_CONFIG_HOME"
PATTERN='is ambiguous|module .* is not installed|TypeError|ReferenceError|Binding loop|Unable to assign|is not defined|Cannot read property|Cannot call method|is not a function|Non-existent attached|Cannot assign|Type .* unavailable|failed to load component|is not a type'
fail=0
# Deux passes : avec les outils du système (données réelles), puis sans aucun (PATH vide : nmcli,
# kscreen-doctor, vinx-backup… absents, comme dans le conteneur de la CI) ; aucune page ne doit
# alors produire d'erreur.
run() {
	name=$1; shift
	run_once "$name" "$@"
	run_once "$name-sans-outils" env PATH=/nonexistent "$@"
}
run_once() {
	name=$1; shift
	out=$(timeout 30 "$@" --screenshot "$T/$name.png" 2>&1)
	# Menu d'application de Plasma : module facultatif, absent des machines de compilation.
	bad=$(printf '%s\n' "$out" | grep -E "$PATTERN" | grep -v 'org.kde.plasma.private.appmenu' | sort -u)
	if [ -n "$bad" ] || [ ! -s "$T/$name.png" ]; then
		echo "== $name"; printf '%s\n' "${bad:-pas de capture}"; fail=1
	fi
}
for p in appearance wallpaper desktop dock notifications office displays sound power network printers drivers \
	accessibility keyboard datetime users backup troubleshoot updates about; do
	run "settings-$p" "$(exe apps/settings/vinx-settings)" --page "$p"
done
for a in store/vinx-store files/vinx-files updates/vinx-updates welcome/vinx-welcome monitor/vinx-monitor \
	calculator/vinx-calculator viewer/vinx-images studio/vinx-studio; do
	[ -x "$(exe apps/$a)" ] && run "$(basename "$a")" "$(exe apps/$a)"
done
# Installer (ADR 0063) : sans fichier, avec un fichier inconnu, et sur le store en mode « Installées ».
[ -x "$(exe apps/installer/vinx-installer)" ] && run installer "$(exe apps/installer/vinx-installer)"
[ -x "$(exe apps/installer/vinx-installer)" ] && run installer-introuvable "$(exe apps/installer/vinx-installer)" "$T/absent.deb"
run store-installed "$(exe apps/store/vinx-store)" --page installed
run shell "$(exe src/vinx-shell)" --preview
for o in control system calendar; do run "shell-$o" "$(exe src/vinx-shell)" --preview --open "$o"; done
[ "$fail" = 0 ] && echo "applications : aucune erreur QML"
exit "$fail"
