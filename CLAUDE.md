# VinX OS — contexte de reprise

Ce fichier est lu au début de chaque conversation. Il résume le projet, les préférences de
l'utilisateur et la façon de travailler. Détails : `README.md`, `docs/`.

## Le projet

Distribution **Debian 13 « trixie »** (amd64) de bureautique, avec son **propre bureau** (« VinX »)
écrit en **Qt 6 / QML / C++** sur l'infrastructure KDE Plasma 6 (KWin Wayland, kscreenlocker,
libtaskmanager, KIO, appmenu ; `plasmashell` est remplacé par `vinx-shell`).
Piliers : simplicité, ergonomie, stabilité. Licence GPL-3.0-or-later (ADR 0012).

L'utilisateur **utilise VinX au quotidien sur son portable** et le fait évoluer avec `vinx-dev`.
Il construit les ISO en local sur une machine **Debian 13** (`sudo ./distro/build.sh`).

## Préférences de l'utilisateur (à respecter)

- **Toujours répondre en français**, interface en français.
- Qualité plutôt que vitesse ; architecture propre, documentée, modulaire ; **un ADR par décision**
  structurante (`docs/adr/NNNN-*.md`).
- **Pas de changement d'architecture majeur sans validation.** Pour le design : montrer des
  **maquettes ou captures avant/après** et laisser choisir (il aime voir avant de décider).
- **Économiser les minutes GitHub Actions** : commiter en local, **pousser une fois par lot**.
  **Plus aucune ISO construite par GitHub Actions** (`iso.yml` seulement à la demande manuelle de
  l'utilisateur) : l'utilisateur construit l'ISO en local et met à jour son portable avec `vinx-dev`.
- Rapporter honnêtement ce qui n'a **pas** pu être testé (pas de matériel réel ici).

## Identité visuelle (ADR 0018 — en vigueur)

Thème **clair** par défaut, **vert du logo `#10DD8C`** comme accent par défaut (encre `#06130D` dessus,
`#0A7A4E` pour le texte vert) ; 8 accents au choix + « Automatique » (ADR 0021), le fond « VinX Logo »
est dessiné en direct à la couleur d'accent, **IBM Plex Sans** (fournie dans `branding/fonts`), formes douces,
icônes d'application pleines sans bordure (ADR 0046), curseurs `vinx-cursors` (ADR 0047), logos officiels pour les
applications tierces, fond « VinX Logo » (logo vert sur grille de points). Règles complètes :
**`docs/DESIGN.md`**. Valeurs : **`branding/tokens.toml`** → `Theme.qml` (généré).
Abandonnés (ne pas réintroduire) : violet/indigo, biseau partout, étiquettes en police technique.

## Organisation du code

| Chemin | Contenu |
|---|---|
| `shell/qml/Vinx/Theme` | `Theme.qml` généré par `shell/tools/gen_theme.py` |
| `shell/qml/Vinx/Controls` | Composants : Button, Switch, Slider, Bevel (forme), Surface, Popover, Menu, AppIcon… |
| `shell/qml/Vinx/System` | Singletons C++ : Network, Wifi (nmcli), Audio (wpctl), Bluetooth, Battery, Session, Preferences, Notifications, Flatpak, DebianPackages, Updates, Printers, Drivers, Accounts, Diagnostics, MenuBridge, Media (MPRIS), Storage… ; analyseurs testés `sysparse.h`, `diagparse.h`, `updateparse.h`, `wpctl.h` |
| `shell/qml/Vinx/Shell` | Bureau : TopBar, Dock, ControlCenter, Toasts, Panels, Search, WifiNetworks, DisplayHotplug… |
| `shell/src/main.cpp` | Process `vinx-shell` (fenêtres layer-shell par écran) |
| `shell/apps/` | `settings` (pages *Page.qml), `store`, `files` (Qt seul, KIO en option : ADR 0054), `calculator`, `viewer` (images et PDF), `installer` (.deb, AppImage, .flatpakref : ADR 0063), `welcome`, `updates` (Mises à jour), `studio` (VinX Studio, ADR 0084, docs/STUDIO.md), `terminal` (Qt Widgets + QTermWidget, compilé seulement en CI Debian) |
| `shell/windowtheme/` | `vinx-window-theme` : décoration de fenêtre Aurorae « pastilles » générée (accent, clair/sombre) |
| `shell/polkitagent/` | `vinx-polkit-agent` : fenêtre de mot de passe administrateur (polkit-qt6, facultatif) |
| `shell/system/` | `vinx-admin` (pkexec, polkit), `vinx-update`, `vinx-snapshots`, `vinx-backup` (documents), `vinx-dev` |
| `shell/translations/`, `shell/common/vinxi18n.h` | Traduction anglaise : `vinx_en.ts` + dictionnaires `en_*.py` ; **tout nouveau texte doit être traduit** (`tools/update_translations.sh`, test `translations-complete`, docs/TRADUCTION.md) |
| `shell/session/` | Session `vinx.desktop`, `vinx-session`, autostart avec relance |
| `shell/sddm/vinx`, `shell/lockscreen` | Connexion et verrouillage |
| `shell/tests/` | Tests QML (qmltestrunner) et C++ (QtTest) |
| `distro/` | ISO : `build.sh`, `live/` (live-build), hooks, `scripts/` (APT, assets), `tests/boot-test.sh` |
| `web/VinX-OS/` | Site de présentation (à copier dans le dépôt `vinx-labs`, voir `web/README.md`) |
| `.github/workflows/` | `shell.yml` (paquet + tests, à chaque poussée sur shell/), `iso.yml` (ISO + test de démarrage QEMU, déclenchement manuel uniquement), `apt-repo.yml` (étiquette `shell-v*`), `checks.yml` |

Préférences utilisateur : `~/.config/vinx/shell.ini` (QSettings, clés `section/clé`).

## Conventions pour chaque modification

1. Coder, puis **construire et tester en local** :
   `cmake -S shell -B <scratchpad>/shell-build && cmake --build <scratchpad>/shell-build -j8 && (cd <scratchpad>/shell-build && ctest)`.
2. Vérifier visuellement : `QT_QPA_PLATFORM=offscreen ./src/vinx-shell --demo --open control --screenshot x.png`,
   `./apps/settings/vinx-settings --page <page> --screenshot x.png`, `./apps/store/vinx-store --search debian:gimp --screenshot x.png`.
   Pour simuler du matériel (nmcli, kscreen-doctor, lpstat, lspci…), mettre de fausses commandes en tête de `PATH`.
3. **Monter la version** : `shell/CMakeLists.txt` (VERSION) + entrée en tête de `shell/debian/changelog`.
4. ADR si décision structurante ; mettre à jour `docs/` concernés.
5. Commit en français avec les lignes d'attribution demandées ; **une poussée par lot** sur la branche
   de travail ; vérifier ensuite le workflow `shell.yml` (Debian 13) et corriger s'il échoue.

## Pièges connus

- Local : Ubuntu, **Qt 6.4**, **sans KIO, LayerShellQt ni QTermWidget Qt 6** (code compilé seulement en CI Debian, Qt 6.8).
  Le code KIO de Fichiers, layer-shell du dock et le Terminal VinX ne se vérifient qu'en CI.
- Couleurs VinX en C++ : `vinxtokens.h` généré (cible `vinx::tokens`) depuis `tokens.toml`.
- Les dépôts Debian (`deb.debian.org`) sont bloqués ici : impossible d'installer des paquets trixie localement.
- Vérifier les **noms de paquets Debian** (ex. `kde-config-gtk-style`, pas `kde-gtk-config` ;
  `fonts-ibm-plex` indisponible → police fournie dans le dépôt).
- Tests : `VINX_TASKS_BACKEND=preview`, `XDG_CONFIG_HOME` isolé, `LANG=C.UTF-8`.
- Qt 6.4 : import explicite du module courant pour les types C++ ; pas de `Qt.alpha` (utiliser `Qt.rgba`).
- L'agent ne peut ni déclencher `workflow_dispatch`, ni pousser d'étiquette, ni créer de secret GitHub.

## En attente

- **Vers la 1.0** : règle d'entrée des fonctions (ADR 0050, remplace le gel de l'ADR 0039) ; suivre `docs/ROADMAP.md` et `docs/RECETTE.md` ;
  l'utilisateur envoie ses retours avec `vinx-dev rapport`. Branche principale : `main`.

- **Dépôt APT** : actif depuis le 18/11/2026 (`https://haitodann.github.io/VinX_OS/apt`, clé dans `distro/keys`).
  Publier = monter la version + étiquette `shell-vX.Y.Z` poussée par l'utilisateur (ou « Run workflow »).
- **Retours de test sur le portable** (jamais testé sur matériel réel) : Wi-Fi natif, écrans et
  bulle de branchement, imprimantes, utilisateurs, pilotes, dépannage, recherche Debian du Store,
  fiche détaillée d'application, mises à jour en arrière-plan, couleurs du menu GRUB.
- **Lot 2 « sans KDE »** : fait (ADR 0028) — extinction et bulles reprises par vinx-shell (services D-Bus KDE),
  agent polkit VinX (libpolkit-qt6-1-dev). Boutons « Avancé… » remplacés (ADR 0030) ;
  restent : comptes en ligne et réseau expert (802.1X, proxy).
- **À vérifier sur une nouvelle ISO** : installation en btrfs, instantanés automatiques, entrée « revenir à un
  état précédent » du menu de démarrage (grub-btrfs, ADR 0031).
- **Se détacher de KDE au maximum** (ADR 0051) : étapes 1 (applications, faite : ADR 0052), 2 (session sans Plasma, en service : ADR 0053), 4 (Fichiers sans KIO : ADR 0054, réseau à faire), 3 (services : briques 1-3 faites, ADR 0058, 0062 ; ensuite Wi-Fi, énergie) puis 5 (compositeur), chacune validée avant.
- Canaux (ADR 0049) : `main` = essai (`vinx-dev`), `stable` = publié par le dépôt APT (« passe en stable »).
- **Nouveau look (ADR 0069, 0.49.0)** : points 1 à 5 faits (coins sans masque dans Fichiers, ombre et filet,
  icônes 64 px, barre d'outils allégée, barre latérale douce) ; coins étendus à toutes les applications VinX
  (0.49.2-0.49.3, CornerFill), barre latérale de Fichiers en couleur (0.49.3) ; applications tierces :
  ombre et coins du bas dépendent de la décoration KWin (à étudier) ; à vérifier sur le X13. Point 6 (barre du haut, bureaux en chiffres) non retenu.
  Icônes de dossiers : variante C appliquée (ADR 0070, 0.49.1). Mouvement, typographie, Bienvenue et
  thème GRUB (maquettes 12-14, ADR 0071, 0.50.0) ; maquettes 9 (dock), 10 (connexion), 11 (barre du haut) en attente.
- **Coins arrondis des fenêtres** : masque OpacityMask retiré, remplacé par l'ADR 0069 (Fichiers). À vérifier sur le portable : défilement naturel (ADR 0068), outils
  du quotidien (ADR 0067 : LibreOffice, Thunderbird, touches multimédia, MPRIS, nettoyage des paquets).
- **Outils du quotidien (ADR 0072, 0.51.0)** : concentration, dispositions (script KWin vinxlayouts), « Reprendre » et recherche
  enrichie, Impr. écran → barre de capture, aide-mémoire Méta+F1, mode Présentation. À vérifier sur le portable (KWin réel).
- **Jeux (ADR 0073, 0.52.0)** : Mode Jeu automatique, superposition Méta+G, Paramètres → Jeux (manettes via pilotes du noyau,
  test des boutons), jaquettes Steam dans le lanceur. À vérifier sur le portable avec une vraie manette et un jeu.
- **Look premium (ADR 0074, 0.53.0)** : points 1 à 4 (Firefox sans double barre, verre par défaut et barre du haut style macOS, palette fraîche et halo, profondeur). À vérifier sur le portable ; point 5 (icônes) en attente.
- **Centre de contrôle en modules (ADR 0075, 0.55.0)** : icône fusionnée et animation abandonnées (ne pas réintroduire) ; icône « deux interrupteurs », ouverture sobre 200 ms, modules (Connexions, Concentration, Apparence, Son), barre du haut à 18 %. À vérifier sur le portable. 
- **Luminosité, dock, fenêtres (ADR 0076, 0.56.0)** : curseur Luminosité (logind), filet du dock, barre latérale flottante et boutons à gauche (Fichiers, Paramètres, Mises à jour). Refusés : menus d'application dans la barre, bureaux hors barre, verrouillage flouté. À vérifier sur le portable.
- **Décisions design 1.0 (ADR 0077, 0.57.0)** : canevas du 11/12 ; retenus 3C (billes VinX dans la barre des applis GTK/Firefox via gtk.css),
  4C (réduire, agrandir, fermer à droite partout), 5B (gris VinX neutres, `gen_colorschemes.py`), 6B (symboles VinX Trait dans le thème d'icônes).
  En attente : planche 1 (dossiers) et 2 (icônes d'applications). À vérifier sur le portable (Firefox, libadwaita).
- **Look premium 2 (ADR 0078, 0.58.0)** : dossiers pastel 2E, menu VinX 3B (ronds pastel), Terminal 4B (fil d'Ariane, Parent, invite bashrc), animations KWin scale/squash, sons `branding/sounds`.
  Puis ADR 0079 (0.59.0) : dossiers ordinaires vert pastel, Téléchargements turquoise, icône Fichiers = dossier vert sans tuile, icônes de code par langage (variante C).
- **Icônes, Firefox, fonds, applis tierces (ADR 0080, 0.60.0)** : Store caddie, Images photo, Paquets colis (sans tuile) ; Firefox via user.js ; 6 fonds dessinés dans le paquet ; ombre Aurorae retirée en 0.60.1 (décalait la barre de titre) : applis tierces à rouvrir ; Firefox : billes par userChrome.css ; halo du logo retiré. À vérifier sur le portable.
- **Fiabilité (ADR 0081, 0.60.2)** : modules du dossier de compilation jamais chargés par /usr/bin, test apps-smoke étendu et lancé en CI après installation (`--installed`), échecs de démarrage signalés (bulle + `~/.local/state/vinx/echecs`), gel du canal stable (corrections seulement), recette rapide section 0. Reste : qmllint en CI. VXS (dépôt HaitoDann/vinx-shell, Rust, MIT/Apache) : shell optionnel, bash reste par défaut (ADR 0082), intégré en 0.61.0 : `distro/vxs.version` (étiquette + SHA-256) → `fetch-vxs.sh` (dépôt APT, ISO), Paramètres → Applications par défaut → Shell des terminaux, « Essayer VXS » dans le Terminal. Nouvelle version de VXS = mettre à jour `distro/vxs.version`.
- **VinX Studio (ADR 0084, 0.63.0)** : `vinx-studio`, le texte QML est la seule source de vérité ; `--guide`, `--check`, `--render` utilisables ici pour créer une page ou un widget. Ajouter un composant = une entrée dans `qml/Vinx/Shell/StudioComponents.js`. À vérifier sur le portable (glisser sous KWin, boîtes de dialogue de fichiers). Étape 2 (ADR 0085, 0.64.0) : « Poser sur le bureau » → `~/.local/share/vinx/widgets`, sans code uniquement (`refusal`, `desktop`), pause après deux arrêts ; à vérifier sur le portable (deux écrans, déplacement).
- **Éditeur du thème (ADR 0086, proposé)** : maquette retenue le 24/12 = « Avant / après » (B) avec le contrôle de lisibilité de A ; architecture à valider par l'utilisateur avant de coder.
- Ensuite : version publique 1.0 (site, ISO signée, guide). Traduction anglaise faite (ADR 0034), y compris Store, accents et scripts.
