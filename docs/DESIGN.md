# Règles de design de VinX OS

Identité en vigueur : **design industriel et tech sobre, vert du logo, thème clair** (ADR 0018).
Ces règles s'appliquent à toute interface : shell, applications VinX, écrans de démarrage et de
connexion, installateur. Les valeurs exactes sont dans [`branding/tokens.toml`](../branding/tokens.toml)
(source unique, générée en `Theme.qml`) ; ce document en donne le sens.

## 1. Couleurs

| Rôle | Clair (défaut) | Sombre | Usage |
|---|---|---|---|
| Fond | `#ECEBE6` blanc cassé chaud | `#121413` | Bureau, arrière-plans |
| Surfaces | `#F8F7F4` | `#1A1C1B` / `#1E2120` | Fenêtres, panneaux, menus |
| Encre (texte) | `#141414` | `#ECECEA` | Texte principal |
| Texte secondaire | `#5F5E5A` | `#A3A6A3` | Sous-titres, descriptions |
| Bordures | `#D8D6CF` | blanc 8 % | Séparations, contours |
| **Accent (défaut : vert du logo)** | `#10DD8C` | `#10DD8C` | Bouton principal, interrupteurs, curseurs, sélection, trait signature |
| Encre sur l'accent | `#06130D` | `#06130D` | Texte posé sur l'accent (**jamais de blanc sur l'accent**) |
| Accent foncé (texte, focus) | `#0A7A4E` | `#10DD8C` | Liens, texte coloré, anneau de focus, bord des contrôles actifs |
| États | succès `#3FA66B` · alerte `#D4A13C` · danger `#E5484D` | idem | Uniquement pour leur sens |

Règles :
- **Un accent à la fois**, utilisé avec parcimonie, jamais en dégradé. Vert du logo par défaut ;
  l'utilisateur choisit parmi 8 couleurs ou « Automatique » (ADR 0021). Valeurs : `[accents]` de
  `branding/tokens.toml` (remplissage, encre, texte — contrastes vérifiés).
- **Le logo prend la couleur d'accent** dans la session (fond « VinX Logo » dessiné en direct,
  Bienvenue, À propos) ; il reste vert hors session : démarrage, connexion, installateur.
- **Thème clair par défaut** ; le sombre est disponible (Paramètres → Apparence).
- Plus aucune trace de l'ancien violet ou de l'indigo (abandonnés, voir ADR 0015 → 0018).

## 2. Contraste (WCAG 2.2 AA)

| Paire | Rapport |
|---|---|
| Encre `#06130D` sur vert `#10DD8C` | 10,6:1 |
| Vert foncé `#0A7A4E` sur surface claire / fond | 5,0:1 / 4,5:1 |
| Vert `#10DD8C` sur surface sombre | 9,6:1 |
| Texte secondaire clair `#5F5E5A` sur surface | 6,1:1 |
| Texte tertiaire clair `#888781` sur fond (indications) | 3,0:1 |

Vérifié automatiquement pour les 8 accents, en clair et en sombre (test `contrast`, `shell/tests/contrast.py`) ;
`#0A7F51` est devenu `#0A7A4E` en novembre 2026 (4,2:1 seulement sur le fond du bureau).

Le vert clair sur fond clair n'atteint que 1,7:1 : les interrupteurs et curseurs actifs ont donc
un **bord vert foncé**, et l'état se lit aussi par la position ou le texte (jamais la couleur seule).

## 3. Typographie

- **IBM Plex Sans** pour toute l'interface (fournie avec `vinx-shell`, licence SIL OFL).
- Hiérarchie par **taille et graisse**, pas par la couleur. Échelle (ADR 0071) : **26** titre de page
  (`fsTitle`), **17** titre de groupe (`fsHeading`, demi-gras, couleur principale), **14** intitulé de
  réglage (`fsRow`, medium), **13** corps et descriptions (`fsMd`, couleur secondaire, contraste AA),
  **12** légendes ; 15 / 20 / 56 restent pour les cas particuliers (sous-titre, ancien titre, horloge).
- Rangées de réglage : 14 px au-dessus et au-dessous, 3 px entre intitulé et description.
- **Pas d'étiquettes en police technique** (pas de monospace décoratif, pas de petites capitales
  à la machine à écrire).

## 4. Formes, espacements, mouvement

- **Formes douces** : coins arrondis partout (`Theme.shapeStyle = "soft"`). Rayons 5–7 px
  (contrôles), 10–12 px (cartes, panneaux), 16 px (dock), 24 % du côté (tuiles d'icônes).
- Le **biseau** (angle coupé du logo) n'est plus une forme d'interface : il ne subsiste que comme
  option cachée (`appearance/shape = bevel`).
- Grille de **4 px** (4, 8, 12, 16, 24, 32). Bordures fines plutôt qu'ombres marquées.
- **Mouvement (ADR 0071)** : une seule courbe de décélération (OutCubic), jamais plus de 200 ms pour
  ce qui répond à un geste. Menus et panneaux : glissent de 8 px depuis leur point d'attache en
  fondu, 150 ms. Fenêtres : effet « scale » de KWin (légère mise à l'échelle + fondu). Dock : l'icône
  monte de 4 px au survol, un rebond unique au lancement d'une application fermée.
- « Réduire les animations » supprime tout mouvement (durées à 0, pas de rebond).

## 5. Icônes

- **Applications VinX et outils système** (ADR 0046) : **tuile pleine, sans bordure**, dégradé doux
  dans la couleur de l'application, pictogramme blanc (encre `#06130D` sur les couleurs claires, vert du
  logo sur la tuile noire du Terminal). **Fichiers, Paramètres et Store** ont un dessin propre
  (`branding/appicons/`).
- **Applications tierces** (Firefox, LibreOffice, Thunderbird…) : **leur logo officiel**, en pleine
  taille, sans tuile ni bordure.
- **Dossiers et types de fichiers** (ADR 0055) : style « Plat VinX », dossier et feuille pleins, une couleur
  par type, pictogramme blanc (`branding/filetypes/`, repris par le thème d'icônes « VinX »).
- **Curseurs** (ADR 0047) : thème `vinx-cursors`, flèche sans queue aux coins arrondis (encre, liseré
  blanc), main = même flèche en vert du logo, attente = grille 2 × 2 qui s'allume dans le sens des aiguilles
  d'une montre. Générés par `branding/cursors/gen_cursors.py`.
- Pictogrammes d'interface : jeu `branding/icons/` au trait 1,8 px, grille 24 px.

## 6. Fond d'écran et écrans système

- Fond par défaut **« VinX Logo »** : blanc cassé, grille de points discrète, **logo vert en grand,
  décalé à droite**. Variante « VinX Logo (sombre) ».
- Fonds VinX proposés : VinX Logo, VinX Logo (sombre), VinX Graphite (les fonds violets « Nebula »
  et « Biseau » sont retirés, ADR 0040).
- Démarrage (Plymouth), menu GRUB, connexion (SDDM), verrouillage : même fond clair à points,
  logo vert, cartes claires, IBM Plex Sans.

## 6 bis. Fenêtres

- **Boutons « pastilles » en haut à droite, partout** (ADR 0077 : applications VinX, KWin, GTK et Firefox via gtk.css), dans l'ordre réduire, agrandir, fermer (comme sous
  Windows). Pastilles de 14 px **toujours en couleur** sur la fenêtre active : réduire orange
  `#FEBC2E`, agrandir vert `#28C840`, fermer rouge `#FF5F57`. Pictogrammes (–, +, ×) au survol.
  Fenêtre inactive : pastilles grises et titre atténué.
- Barre de titre de 40 px, titre centré en IBM Plex Sans demi-gras, coins supérieurs arrondis
  (10 px), contour d'un pixel. Thème Aurorae généré par `vinx-window-theme` (ADR 0024).
- Terminal VinX : **toujours sombre**, IBM Plex Mono 11,5 pt, onglets soulignés à la couleur d'accent,
  arborescence du dossier courant à gauche (ADR 0025).

## 7. Ergonomie

- **Densité confortable** : cibles ≥ 24 px (barre), ≥ 28 px (contrôles).
- **Tout au clavier** : ordre de tabulation logique, focus visible (anneau vert foncé 2 px),
  raccourcis affichés dans les menus, `Échap` ferme l'élément le plus haut.
- **Barre minimale** : un indicateur n'apparaît que s'il apporte une information.
- **Calme** : rien ne clignote ni ne bouge sans action de l'utilisateur.
- **Pages natives VinX** pour les réglages courants ; un lien « Avancé… » vers KDE pour les cas rares.

## Historique de l'identité

Gris foncé + violet (abandonné : générique) → biseau partout (abandonné : trop chargé) →
**industriel clair et vert** (en vigueur). Détails : ADR 0015, 0017, 0018.

## VinX épuré (ADR 0064)

- **Réglages en listes groupées** : une surface arrondie par groupe, traits fins décalés entre les lignes ;
  pas de carte encadrée par ligne.
- **Texte** : quatre tailles (légende 12, texte 13, sous-titre 15, titre 20) ; intitulés de section en
  minuscules grises, jamais en MAJUSCULES espacées.
- **Sombre** : fond `#0F1211`, fenêtre `#1A1F1D`, panneau `#242A27` ; on sépare par le niveau de gris,
  pas par des bordures.
- **Barre du haut** : logo et application à gauche ; espaces, pilule d'état et heure à droite.
- **Fenêtres VinX** : en-tête intégré (`WindowChrome`), pastilles à droite dans la barre d'outils.

## Look premium (ADR 0074, 0.53.0)
- Effet verre activé par défaut : barre du haut 30 px translucide (style macOS), panneaux et dock floutés.
- Palette claire fraîche (fond `#EEF2F0`, surfaces `#FBFCFC`) ; halo d'accent sur le fond « VinX Logo ».
- Grande ombre douce sur la fenêtre active ; fenêtres inactives légèrement assombries (diminactive).
