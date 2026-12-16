# ADR 0081 — VXS, le shell VinX, livré comme shell optionnel

- Statut : accepté (16/12/2026)
- Projet : [HaitoDann/VinX-Shell](https://github.com/HaitoDann/VinX-Shell) (Rust, licence MIT ou Apache-2.0)

## Contexte

VXS (« VinX Shell ») est un shell écrit pour VinX OS : valeurs typées (pas de redécoupage, donc pas
d'injection), toute erreur arrête le script, permissions déclarées par script (`needs { … }`)
appliquées par le noyau (Landlock), `--dry-run` natif, journal d'audit, aide en français. Il n'imite
pas bash : il apporte une sécurité que bash, zsh ou fish n'ont pas, en accord avec le pilier
« stabilité ». Il n'est pas compatible POSIX, n'a pas encore de contrôle des tâches (Ctrl-Z, `fg`)
et ne lit pas `~/.profile`. Sa relecture de sécurité a été faite par son auteur ; un audit extérieur
manque. Vérifié le 16/12/2026 sur la version figée : compilation et tests réussis (fuzzing compris).

## Décision

1. **Livré, pas imposé** : le paquet `vxs` est installé sur l'ISO et publié dans le dépôt APT VinX.
   Il s'inscrit dans `/etc/shells` ; **bash reste le shell par défaut** des comptes et `/bin/sh`
   n'est pas touché. L'utilisateur l'adopte avec `chsh -s /usr/bin/vxs`.
2. **Version figée** : `distro/scripts/build-vxs.sh` construit une version précise de VinX-Shell
   (`VXS_REF`, un commit) ; la monter est un changement relu, comme pour une dépendance.
3. **Construction** : le Rust de Debian 13 (1.85) est trop ancien pour les dépendances de VXS
   (1.89) ; le script installe Rust par rustup dans un dossier temporaire si besoin, compile, puis
   assemble le paquet avec `dpkg-deb` (pas de `cargo-deb`). Appelé par `distro/build.sh` (facultatif :
   l'ISO se construit sans `vxs` si la construction échoue ; `VINX_NO_VXS=1` pour l'omettre,
   `VXS_DEB=` pour un paquet déjà construit) et par le workflow `apt-repo.yml`.
4. **Licence** : MIT/Apache-2.0, compatible avec une distribution GPL-3.0 ; noté dans `docs/LICENCES.md`.

5. **Paramètres → Terminal** (0.61.0) : choix « Bash / VXS » pour le Terminal VinX seulement
   (clé `terminal/shell` de `shell.ini`, lue à chaque nouvel onglet). Le shell de connexion du compte
   n'est pas changé (`chsh` reste manuel) : la session, `~/.profile` et ssh gardent bash. Choix grisé
   si `/usr/bin/vxs` est absent ; si VXS disparaît, le Terminal revient à bash.

## Étapes suivantes (chacune validée avant)

- Outil pilote réécrit en VXS (`vinx-backup`) pour profiter de `needs` et du dry-run.
- VXS shell par défaut : **pas avant la 1.0** ni avant un audit de sécurité extérieur, le contrôle
  des tâches et la lecture des variables de `~/.profile`.

## Non vérifié ici

Construction dans `distro/build.sh` sur Debian 13 réelle et dans le workflow (non déclenché),
installation dans l'ISO, confinement Landlock sur le noyau du portable.
