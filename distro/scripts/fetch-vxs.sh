#!/bin/sh
# Télécharge le paquet de VXS (ADR 0082) depuis la Release GitHub épinglée dans distro/vxs.version
# et vérifie son empreinte. Usage : fetch-vxs.sh <dossier de destination>
# VXS est facultatif : en cas d'échec (réseau, empreinte), avertissement et code 0, sans paquet.
set -eu
DEST="$1"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC2046 # découpage voulu : « étiquette sha256 »
set -- $(grep -v '^#' "$DIR/vxs.version" | head -1)
TAG="$1"; SUM="$2"
URL="https://github.com/HaitoDann/vinx-shell/releases/download/$TAG/vxs_amd64.deb"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
if ! curl -fsSL --retry 3 -o "$TMP/vxs_amd64.deb" "$URL"; then
	echo "AVERTISSEMENT : VXS $TAG non téléchargé ($URL) ; construit sans VXS." >&2; exit 0
fi
if [ "$(sha256sum "$TMP/vxs_amd64.deb" | cut -d' ' -f1)" != "$SUM" ]; then
	echo "AVERTISSEMENT : empreinte de VXS $TAG incorrecte ; paquet écarté." >&2; exit 0
fi
mkdir -p "$DEST"
cp "$TMP/vxs_amd64.deb" "$DEST/vxs_${TAG#v}_amd64.deb"
echo "VXS $TAG ajouté dans $DEST"
