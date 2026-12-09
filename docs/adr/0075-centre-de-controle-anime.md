# ADR 0075 — Centre de contrôle : icône fusionnée et ouverture animée

Date : 09/12/2026 — Statut : accepté (0.54.0)

## Contexte
Maquette « 9 bis » validée : une seule icône dans la barre du haut réunit les réglages, et l'ouverture
du centre de contrôle montre cette icône qui se divise vers les modules. Barre du haut plus transparente,
inspirée de macOS.

## Décision
- `ControlGlyph` (Controls) : arc (son), Wi-Fi (estompé hors connexion), quatre points. Remplace
  l'icône Wi-Fi et l'icône « réglages » de la barre ; batterie, son coupé, Ne pas déranger et musique
  restent des indicateurs à part.
- `Popover.unfold` : le panneau grandit depuis le centre de l'icône (460 ms, Easing.OutBack), se
  replie en 260 ms.
- `ControlCenter.play()` : chaque tuile part de l'icône, décalée de 70 ms, avec léger dépassement ;
  un arc vole vers le curseur du son puis s'efface. `Theme.reduceMotion` : aucun mouvement.
- Barre du haut : opacité 18 % (clair) / 24 % (sombre) quand l'effet verre est actif.

## Conséquences
Lisibilité de la barre dépendante du flou KWin (sans flou, le fond se voit davantage). Non vérifié
ici : fluidité réelle sur le portable, flou KWin.
