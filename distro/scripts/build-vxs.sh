#!/bin/sh
# Construit le paquet Debian de VXS, le shell VinX (ADR 0081), dans le dossier donné.
#
#   distro/scripts/build-vxs.sh <dossier-de-sortie>
#
# Variables :
#   VXS_REF   version figée de HaitoDann/VinX-Shell (commit ou étiquette) ; par défaut celle ci-dessous
#   VXS_SRC   dossier des sources déjà présent (au lieu de cloner)
#   VXS_DEB   paquet .deb déjà construit (artefact de la CI de VinX-Shell) : simplement copié
#
# Le Rust de Debian 13 (1.85) est trop ancien pour les dépendances de VXS (1.89 demandé) : si le
# cargo présent ne suffit pas, une chaîne Rust est installée par rustup dans un dossier temporaire,
# sans rien toucher au système. Le paquet est assemblé avec dpkg-deb (pas besoin de cargo-deb).
set -eu

OUT="${1:?usage: build-vxs.sh <dossier-de-sortie>}"
VXS_REF="${VXS_REF:-61461362129a039b71de5618ff9d5f64bb66aa46}"
VXS_URL="https://github.com/HaitoDann/VinX-Shell"
RUST_MIN="1.89"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

if [ -n "${VXS_DEB:-}" ]; then
	cp "$VXS_DEB" "$OUT/"
	echo "    VXS : paquet fourni $(basename "$VXS_DEB")"
	exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [ -n "${VXS_SRC:-}" ]; then
	SRC="$(cd "$VXS_SRC" && pwd)"
else
	SRC="$TMP/src"
	git init -q "$SRC"
	git -C "$SRC" fetch -q --depth 1 "$VXS_URL" "$VXS_REF"
	git -C "$SRC" checkout -q FETCH_HEAD
fi

# Chaîne Rust : celle du système si elle est assez récente, sinon rustup dans $TMP.
ver_ok() { [ "$(printf '%s\n%s\n' "$RUST_MIN" "$1" | sort -V | head -n1)" = "$RUST_MIN" ]; }
CARGO=""
if command -v cargo >/dev/null 2>&1; then
	v="$(cargo --version | awk '{print $2}')"
	ver_ok "$v" && CARGO=cargo
fi
if [ -z "$CARGO" ]; then
	echo "    VXS : installation temporaire de Rust (rustup, Rust $RUST_MIN ou plus récent requis)"
	export RUSTUP_HOME="$TMP/rustup" CARGO_HOME="$TMP/cargo"
	curl -sSf https://sh.rustup.rs | sh -s -- -y -q --profile minimal --no-modify-path >/dev/null
	CARGO="$CARGO_HOME/bin/cargo"
fi

echo "    VXS : compilation ($(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || echo sources locales))"
CARGO_TARGET_DIR="$TMP/target" "$CARGO" build --release --locked -q --manifest-path "$SRC/Cargo.toml"

VERSION="$(sed -n 's/^version *= *"\(.*\)"/\1/p' "$SRC/Cargo.toml" | head -n1)"
PKG="$TMP/pkg"
install -Dm755 "$TMP/target/release/vxs" "$PKG/usr/bin/vxs"
install -Dm644 "$SRC/packaging/etc/vxs/config.vxs" "$PKG/etc/vxs/config.vxs"
install -Dm644 "$SRC/packaging/vxs.1.gz" "$PKG/usr/share/man/man1/vxs.1.gz"
install -Dm644 "$SRC/README.md" "$PKG/usr/share/doc/vxs/README.md"
install -Dm644 "$SRC/SECURITE.md" "$PKG/usr/share/doc/vxs/SECURITE.md"
mkdir -p "$PKG/usr/share/doc/vxs/examples/lib"
cp "$SRC"/examples/*.vxs "$PKG/usr/share/doc/vxs/examples/"
cp "$SRC"/examples/lib/*.vxs "$PKG/usr/share/doc/vxs/examples/lib/"
install -Dm644 "$SRC/editors/vscode/syntaxes/vxs.tmLanguage.json" "$PKG/usr/share/vxs/vxs.tmLanguage.json"
mkdir -p "$PKG/DEBIAN"
for s in postinst postrm; do
	sed '/#DEBHELPER#/d' "$SRC/packaging/debian/$s" > "$PKG/DEBIAN/$s"
	chmod 755 "$PKG/DEBIAN/$s"
done
echo /etc/vxs/config.vxs > "$PKG/DEBIAN/conffiles"
DEPS="$(dpkg-shlibdeps -O -e"$PKG/usr/bin/vxs" 2>/dev/null | sed 's/^shlibs:Depends=//' || true)"
cat > "$PKG/DEBIAN/control" <<EOF
Package: vxs
Version: $VERSION
Architecture: amd64
Maintainer: VinX OS <vinx@localhost>
Section: shells
Priority: optional
Depends: debianutils, ${DEPS:-libc6}
Installed-Size: $(du -sk "$PKG/usr" "$PKG/etc" | awk '{s+=$1} END {print s}')
Homepage: $VXS_URL
Description: VXS (VinX Shell) : un shell sécurisé à valeurs typées
 VXS est le shell de VinX OS : valeurs typées, erreurs qui arrêtent le script,
 permissions déclarées par script (needs) appliquées par Landlock, --dry-run
 natif et journal d'audit. Installé comme shell optionnel : bash reste le shell
 par défaut ; « chsh -s /usr/bin/vxs » pour l'adopter.
EOF
dpkg-deb --root-owner-group -Zxz --build "$PKG" "$OUT/vxs_${VERSION}_amd64.deb" >/dev/null
echo "    VXS : $OUT/vxs_${VERSION}_amd64.deb"
