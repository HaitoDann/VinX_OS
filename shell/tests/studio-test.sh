#!/bin/sh
# VinX Studio (ADR 0084) : commandes sans fenêtre et suivi du fichier en direct.
# Usage : studio-test.sh CHEMIN_DE_VINX_STUDIO
set -u
STUDIO=$1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export XDG_CONFIG_HOME="$T/config" XDG_STATE_HOME="$T/state" XDG_DATA_HOME="$T/data" HOME="$T" LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen
fail=0
bad() { echo "ÉCHEC : $1"; fail=1; }
HEAD='import QtQuick
import Vinx.Theme
import Vinx.Controls
'

# L'aide-mémoire donné à Claude ne contient que des exemples valides.
"$STUDIO" --guide >"$T/guide.md" 2>"$T/err" || bad "--guide"
[ -s "$T/err" ] && { cat "$T/err"; bad "--guide écrit des erreurs"; }
grep -q 'wifi' "$T/guide.md" || bad "--guide sans la liste des icônes"
awk -v d="$T" '/^```qml/ {n++; f=1; next} /^```/ {f=0} f {print > (d "/exemple" n ".qml")}' "$T/guide.md"
for f in "$T/exemple2.qml" "$T/exemple3.qml"; do
	"$STUDIO" --check "$f" >"$T/out" 2>&1 || { cat "$T/out"; bad "exemple du guide : $f"; }
done

# Erreurs : code 1, bonne ligne, et rien n'est exécuté.
printf '%sColumn {\n    Label { texte: "a" }\n}\n' "$HEAD" >"$T/a.qml"
"$STUDIO" --check "$T/a.qml" >"$T/out" 2>&1 && bad "propriété inconnue acceptée"
grep -q "a.qml:5: " "$T/out" || { cat "$T/out"; bad "ligne de l'erreur"; }
printf '%sColumn {\n    Label { text: "a" \n' "$HEAD" >"$T/b.qml"
"$STUDIO" --check "$T/b.qml" >/dev/null 2>&1 && bad "accolade manquante acceptée"
printf 'import QtQuick\nimport "http://exemple.invalid/x"\nItem {}\n' >"$T/c.qml"
"$STUDIO" --check "$T/c.qml" >"$T/out" 2>&1 && bad "import distant accepté"
printf '%simport Vinx.System\nColumn {\n    Component.onCompleted: Preferences.setValue("test/execute", 1)\n    Label { text: "a" }\n}\n' "$HEAD" >"$T/d.qml"
"$STUDIO" --check "$T/d.qml" >"$T/out" 2>&1 || { cat "$T/out"; bad "code valide refusé"; }
grep -q "note : " "$T/out" || bad "le code n'est pas signalé"
"$STUDIO" --render "$T/d.png" "$T/d.qml" >/dev/null 2>&1 || bad "--render"
[ -s "$T/d.png" ] || bad "--render sans image"
"$STUDIO" --screenshot "$T/d2.png" "$T/d.qml" >/dev/null 2>&1 || bad "ouverture d'un fichier avec du code"
grep -rq execute "$T/config" 2>/dev/null && bad "du code a été exécuté sans accord"
"$STUDIO" --check "$T/absent.qml" >/dev/null 2>&1; [ $? -eq 2 ] || bad "fichier absent"

# Un autre programme change le fichier ouvert (remplacé, comme le font les éditeurs) : l'aperçu suit.
cp "$T/exemple2.qml" "$T/l.qml"
"$STUDIO" --view design --screenshot "$T/avant.png" "$T/l.qml" >/dev/null 2>&1
sed 's/Nouvelle page/Tout autre titre/' "$T/l.qml" >"$T/l2.qml"
(sleep 0.6; cp "$T/l2.qml" "$T/.tmp"; mv "$T/.tmp" "$T/l.qml") &
"$STUDIO" --delay 2500 --view design --screenshot "$T/apres.png" "$T/l.qml" >/dev/null 2>&1
wait
cmp -s "$T/avant.png" "$T/apres.png" && bad "le fichier changé ailleurs n'est pas rechargé"

[ "$fail" = 0 ] && echo "studio : OK"
exit "$fail"
