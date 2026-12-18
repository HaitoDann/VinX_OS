# ADR 0082 — VXS, shell optionnel de VinX OS

- Statut : accepté (18/12/2026) ; mis en œuvre en 0.61.0
- Projet : VXS — VinX Shell, dépôt `HaitoDann/vinx-shell` (Rust, licence MIT OR Apache-2.0,
  version 1.0.0-beta.2 au 18/12/2026)

## Contexte

VXS est un shell écrit en Rust par l'auteur de VinX OS. Ses principes sont proches des piliers de
VinX (simplicité, stabilité, sécurité) :
- valeurs typées : une variable vaut toujours un seul argument, donc pas d'injection ;
- toute erreur arrête le script ;
- permissions déclarées (`needs { … }`) et confinement par le noyau (Landlock, seccomp) ;
- `vxs undo` (corbeille), `--dry-run`, journal d'audit, secrets jamais affichés ;
- pas de `sh -c`.

Il est livré en binaire statique avec un paquet Debian (`cargo deb`). Son paquet n'installe que
`/usr/bin/vxs`, `/etc/vxs/config.vxs`, la page de manuel, la documentation et la grammaire de
coloration, et s'ajoute à `/etc/shells`. Il ne change le shell de personne (`VINX_OS.md` du dépôt).

## Décision

1. **VXS est préinstallé comme shell optionnel**. **Bash reste le shell par défaut** pour la 1.0 publique ;
   les scripts du système (`#!/bin/sh`, `#!/bin/bash`) ne sont jamais touchés.
2. **Licence** : MIT OR Apache-2.0 est compatible avec la GPL-3.0-or-later de VinX OS ; le paquet
   garde sa propre licence.
3. **Distribution** : le paquet `vxs` vient du **dépôt APT VinX**, construit par la CI de VXS
   (artefact `vxs-deb`) puis ajouté par `distro/scripts/make-apt-repo.sh`, signé avec la clé du
   dépôt. Pas de binaire copié à la main dans l'ISO. L'ISO l'installe depuis ce dépôt (liste des
   paquets de live-build).
4. **Intégration au bureau**, sans dépendance de vinx-shell envers VXS (tout reste facultatif si
   le paquet est absent) :
   - Paramètres → Terminal : choix « Shell : Bash (par défaut) / VXS », par `chsh` via
     `vinx-admin` (pkexec), avec un bouton « Revenir à Bash » ;
   - Terminal VinX : entrée « Essayer VXS » dans le menu « + », qui ouvre un onglet `vxs` sans
     rien changer au compte ;
   - invite : l'invite VXS existe déjà (`VINX_OS.md` du dépôt VXS) ; le Terminal VinX lui passe
     `VINX_ACCENT` comme à bash ;
   - Fichiers : les fichiers `.vxs` ont une icône de code et s'ouvrent dans l'éditeur de texte.
5. **Passage en shell par défaut** : décision séparée (nouvel ADR), au plus tôt quand VXS sera en
   version stable 1.x, après au moins une version de VinX où il aura servi en optionnel, et après la
   recette (connexion console, ssh, scp, rsync, git, sessions graphiques).

## Conséquences

- Aucun risque pour la session : un VXS cassé n'empêche ni la connexion ni le bureau (bash reste
  le shell des comptes, et les échecs de `vxs` restent dans le Terminal).
- Le dépôt APT VinX publie un deuxième paquet, qui a son propre rythme de versions.
- Les traductions des nouveaux textes (Paramètres, Terminal) suivent la règle habituelle.

## Mise en œuvre (à faire, lot séparé)

1. Dans la CI de VXS, publier l'artefact `vxs-deb` sur chaque version.
2. Dans `apt-repo.yml`, récupérer le `.deb` de la dernière version de VXS et l'ajouter au dépôt.
3. Dans l'ISO, ajouter `vxs` à la liste des paquets.
4. Côté bureau : réglage dans Paramètres, entrée « Essayer VXS » dans le Terminal, icône `.vxs`.

## Non vérifié

Je n'ai pas construit ni lancé VXS dans ce lot ; il faudra le passer à la recette sur le portable
avant de l'activer dans l'ISO.

## Mise en œuvre (0.61.0)

- Version épinglée : `distro/vxs.version` (étiquette + SHA-256 du paquet, lu dans `SHA256SUMS` de la
  Release). `distro/scripts/fetch-vxs.sh` télécharge et vérifie ; en cas d'échec, avertissement et
  rien d'ajouté (VXS reste facultatif). Utilisé par `apt-repo.yml` et `distro/build.sh`.
  Retenu : **v1.0.0-beta.1** (la beta.2 n'a pas encore de Release au 18/12/2026).
- vinx-shell : `Suggests: vxs` (pas de dépendance) ; `vinx-admin login-shell bash|vxs` (seulement
  le compte qui lance pkexec, deux chemins fixes présents dans `/etc/shells`) ; Paramètres →
  Applications par défaut → « Shell des terminaux » ; Terminal : « Essayer VXS dans un onglet »
  (menu du bouton +, visible si `/usr/bin/vxs` existe) ; `.vxs` : icône de code (shell).
- Vérifié ici : paquet de la Release (empreinte, contenu, `vxs --version`, `vxs -c`), validation des
  arguments de vinx-admin, rendu de la page de Paramètres sans VXS. **Non vérifié** : changement
  réel de shell (pkexec, usermod), onglet VXS dans le Terminal (QTermWidget compilé seulement en CI).
