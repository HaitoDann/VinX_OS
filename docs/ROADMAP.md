# Roadmap

État au 2 décembre 2026 — shell 0.44.0. Phase en cours : **consolidation vers la 1.0**. Le gel des fonctions
(ADR 0039) est remplacé par une règle d'entrée (ADR 0050) : une nouveauté entre si elle est maquettée, validée et
testable. En parallèle : **se détacher de KDE** (ADR 0051), étape par étape.

| Phase | Contenu | État |
|---|---|---|
| 0 — Fondations | Monorepo, ADR, CI, branding, licence (GPL-3) | ✅ |
| 1 — ISO | live-build trixie, Calamares (chiffrement, Secure Boot, btrfs), Plymouth, GRUB, SDDM VinX | ✅ |
| 2 — Design | Identité claire et verte, tokens, icônes, IBM Plex Sans, accents (ADR 0018, 0021) | ✅ |
| 3 — Shell | Barre, dock, centre de contrôle, notifications (et historique), recherche, widgets, menu global, verrouillage, extinction, agent polkit (ADR 0028), zone de notification (ADR 0057), emoji, agenda, animations « VinX vivant » (ADR 0060, 0061) | ✅ |
| 4 — Paramètres | Pages natives (écrans, Wi-Fi, Bluetooth, son, énergie, imprimantes, pilotes, utilisateurs, sauvegarde, dépannage, mises à jour, accessibilité, clavier, raccourcis, applications par défaut) | ✅ à valider sur matériel |
| 5 — Applications | Store, Fichiers (sans KIO ; Ouvrir avec, Propriétés, Favoris, réseau et téléphones par gvfs : ADR 0059 ; aperçu rapide), Terminal, Mises à jour, Moniteur, Capture et enregistrement d'écran, Presse-papiers, Images et PDF, Calculatrice | ✅ à valider sur matériel |
| 5 quater — Installation d'applications | Installer : ouvrir un `.deb`, une `.AppImage` ou un `.flatpakref` téléchargé (ADR 0063, maquette A) | ✅ à vérifier sur le portable |
| 5 quinquies — VinX Studio | Dessiner une page de Paramètres ou un widget, en QML (ADR 0084, [guide](STUDIO.md)) ; étape 2 à valider : poser ses widgets sur le bureau | ⏳ à voir sur le portable |
| 5 bis — Système | Instantanés btrfs + retour arrière au démarrage (ADR 0031), sauvegarde des documents | ✅ à valider sur ISO neuve |
| 5 ter — Traduction | Anglais (ADR 0034) | ✅ sauf catalogue du Store, noms d'accents, messages des scripts |
| **6 — Consolidation** | Gel des fonctions, recette sur matériel ([RECETTE.md](RECETTE.md)), corrections, qualité | ⏳ **en cours** |
| 7 — Publication 1.0 | ISO signée, site (vinxlabs.fr/VinX-OS), guide utilisateur, notes de version | à venir |

## Phase 6 — Consolidation (détail)

| # | Étape | Qui | État |
|---|---|---|---|
| 6.1 | Gel des fonctions 1.0, liste « après 1.0 » (ADR 0039) | Claude | ✅ |
| 6.2 | Nettoyage du dépôt, branche `main` | Claude | ✅ |
| 6.3 | Activer le dépôt APT ([APT.md](APT.md)) | utilisateur | ✅ |
| 6.4 | ISO neuve, installation btrfs, déroulé de [RECETTE.md](RECETTE.md) | utilisateur | ⏳ |
| 6.5 | Corrections issues de la recette (1er rapport : 0.26.4 ; version unique et fonds, ADR 0040) | Claude | ⏳ |
| 6.6 | Traduction restante (Store, accents, notifications des scripts, installateur, écran de connexion) | Claude | ✅ |
| 6.7 | Passe de qualité : relecture de code, tests manquants, cohérence visuelle, accessibilité clavier/contrastes, absence de commandes système (contrastes testés, menus au clavier, outils installés testés, boucles de liaison, fumée de toutes les pages, outils administrateur relus et testés, shellcheck des scripts du shell) | Claude | ✅ |
| 6.8 | Vérification des licences des éléments fournis (polices, logos tiers, fonds) — [LICENCES.md](LICENCES.md) | Claude | ✅ |

## Lot design (gel levé, 20/11/2026)

| # | Étape | État |
|---|---|---|
| D.1 | Écran de connexion : panneau latéral, thème de la session, Breeze ne le remplace plus (ADR 0041) | ✅ à voir sur le portable |
| D.2 | Fenêtres aimantées : aperçu VinX (ADR 0042) | ✅ à voir sur le portable |
| D.3 | Icônes des utilitaires par défaut (ADR 0043) | ✅ |
| D.4 | Animations et transitions : « VinX vivant » (ADR 0061, 0.41-0.42) | ✅ à voir sur le portable |
| D.5 | Variantes du fond « VinX Logo » (maquette du 20/11) | en attente du choix |
| D.6 | Espaces de travail (ADR 0044) : étape 1 — menu, noms, Méta+1…9, bandeau | ✅ à voir sur le portable |
| D.7 | Espaces : couleur par espace (accent et logo du fond, sans halo), étape 2 | ✅ à voir sur le portable |
| D.9 | Essentiels du quotidien dans l'ISO : correcteur français, exFAT/NTFS, MTP/SMB, codecs GStreamer, numérisation (Skanlite, scanners sans pilote), pare-feu ufw actif | ✅ à vérifier sur une ISO neuve |
| D.8 | Espaces : tiroir latéral et documents récents (étapes 3 et 4) | ✖ abandonné (ADR 0044) |

## Se détacher de KDE (ADR 0051)

| Étape | Contenu | État |
|---|---|---|
| 1 | Applications KDE remplacées (ADR 0052) | ✅ |
| 2 | Session VinX sans Plasma (ADR 0053) | ✅ en service depuis le 30/11 |
| 3 | Services de kded (ADR 0058) : 1. zone de notification ✅ · 2. modules inutiles ✅ · 3. agent Bluetooth VinX (ADR 0062) ✅ à vérifier sur le portable · 4. mots de passe Wi-Fi/VPN · 5. énergie (powerdevil) · 6. touches, menu global, imprimantes… au cas par cas | ⏳ |
| 4 | Fichiers sans KIO (ADR 0054) ; réseau et téléphones par gvfs (ADR 0059) | ✅ à vérifier sur le portable |
| 5 | Compositeur : garder KWin seul (ADR dédié à écrire) | à venir |

## Lots livrés depuis la 0.29

| Version | Lot | ADR |
|---|---|---|
| 0.30-0.31 | Retours du portable, filet de sécurité (session de secours, canal « stable ») | 0049, 0050 |
| 0.32-0.34 | Sans KDE : applications remplacées, session sans Plasma en essai, Fichiers sans KIO | 0051-0054 |
| 0.35 | Icônes des dossiers et fichiers « Plat VinX » | 0055 |
| 0.36-0.38 | Zone de notification, page Bluetooth, bascule sans Plasma, services kded (briques 1-2) | 0053, 0056-0058 |
| 0.39 | VinX au quotidien : applications par défaut, Fichiers enrichi, sécurité automatique | 0059 |
| 0.40 | Historique des notifications, raccourcis, emoji, aperçu rapide, agenda, enregistrement d'écran | 0060 |
| 0.41-0.42 | VinX vivant (animations, verre, jauges) et retours du portable ; applications dans leur propre scope systemd | 0061 |
| 0.43 | Agent d'association Bluetooth VinX | 0062 |
| 0.44 | Installer : .deb, AppImage, .flatpakref | 0063 |

## Phase 7 — Publication 1.0

1. Version `1.0.0` (shell et ISO), étiquette `shell-v1.0.0`, entrée de changelog « 1.0 ».
2. ISO `vinx-1.0-amd64.iso` + `SHA256SUMS` + `SHA256SUMS.asc` (signée avec la clé du projet), publiée en
   *release* GitHub.
3. Site `vinxlabs.fr/VinX-OS/` (sources : `web/`), guide nouveaux utilisateurs, notes de version,
   configuration requise et matériel testé.
4. Modèles de tickets GitHub (bogue, matériel), `CONTRIBUTING.md`, `SECURITY.md`.

## Après 1.0

Comptes en ligne, réseau expert (802.1X, proxy), lecteur PDF VinX, autres langues, ISO arm64.
