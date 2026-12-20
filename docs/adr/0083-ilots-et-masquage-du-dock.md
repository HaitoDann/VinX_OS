# ADR 0083 — Îlots et masquage du dock

- Statut : accepté (18/12/2026, maquettes « Maquettes du dock », variante C)
- Version : 0.62.0

## Contexte

Le dock flotte au centre ; de part et d'autre, une bande de fond d'écran reste vide sous les
fenêtres agrandies. Variantes montrées : A (dock qui s'élargit), B (panneau pleine largeur),
C (îlots flottants), D (fenêtres sous le dock). L'utilisateur retient **C**, avec un dock qui
disparaît en plein écran ou, au choix, n'apparaît que quand le pointeur est en bas.

## Décision

- Deux îlots en verre, dans la même surface que le dock (fenêtre pleine largeur, masque
  d'entrée = plateau + îlots, propriété `inputRects` lue par `main.cpp`) :
  - à gauche, le lecteur média (MPRIS : pochette, titre, lecture/pause, suivant), visible
    seulement quand un lecteur est présent ;
  - à droite, la corbeille seule, sans tuile (0.62.2) : clic = ouvrir dans Fichiers,
    fichiers déposés dessus = mis à la corbeille (`gio trash`). Icône VinX « flat »
    (`branding/appicons/trash.svg`, choisie le 20/12 parmi 4 styles), une seule pour vide et pleine,
    reprise dans le thème d'icônes (`user-trash`, `user-trash-full`).
- Clé `dock/islands` (vrai par défaut), seulement pour le dock en bas.
- Masquage `dock/hide` : `never`, `fullscreen` (par défaut, fenêtre active en plein écran),
  `always`. L'ancienne clé `dock/autohide` (booléen) est reprise : vrai = `always`.
- Paramètres → Dock : « Masquer le dock » (Jamais / En plein écran / Toujours) et
  « Îlots à côté du dock ».

## Conséquences

- Les zones vides autour du dock restent transparentes au pointeur.
- Non vérifié ici : rendu KWin réel, flou derrière les îlots (le flou ne couvre que le plateau),
  comportement du plein écran avec KWin.
