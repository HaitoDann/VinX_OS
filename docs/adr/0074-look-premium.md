# ADR 0074 — Look premium : verre, profondeur, palette fraîche

Date : 09/12/2026 — Statut : accepté (0.53.0)

## Contexte
Le rendu était jugé plat : effet verre désactivé par défaut, surfaces presque opaques, beige chaud,
fenêtres sans profondeur, Firefox avec une double barre. Maquette avant/après validée (points 1 à 4),
barre du haut inspirée de la barre des menus de macOS.

## Décision
1. **Firefox** : `browser.tabs.inTitlebar=1` (onglets dans la barre de titre).
2. **Verre par défaut** (`appearance/glass=true`) : barre du haut à ~45 % d'opacité, panneaux 55 %,
   surfaces fortes 78 % ; flou KWin derrière. Barre ramenée à 30 px, icônes d'état sans pastille.
3. **Palette claire fraîche** : fond `#EEF2F0`, surfaces `#FBFCFC`, bordures `#E1E6E4` ; fond d'écran
   avec halo radial de la couleur d'accent et halo bleu discret.
4. **Profondeur** : ombre des fenêtres VinX plus grande et plus douce (active), effet KWin
   `diminactive` (force 8, hors panneaux et bureau).
Le point 5 (icônes cohérentes) reste à décider.

## Conséquences
Un peu plus de travail GPU (flou) : interrupteur « Effet verre » dans Apparence pour revenir aux
surfaces pleines. Non vérifié ici : flou KWin réel, diminactive, boutons CSD de Firefox, ombres réelles.
