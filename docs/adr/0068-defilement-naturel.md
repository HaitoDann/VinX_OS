# ADR 0068 — Défilement naturel du pavé tactile

- Statut : accepté (04/12/2026, retour des testeurs : le sens du défilement agaçait)
- Contexte : KWin garde le sens « classique » de libinput (glisser vers le haut fait monter la page).
  Les testeurs, habitués aux téléphones et aux Mac, attendent l'inverse sur un pavé tactile.

## Décision

- Pavé tactile : **défilement naturel par défaut** (`input/naturalScroll`, vrai par défaut).
- Souris : sens de la molette inchangé par défaut (`input/naturalScrollMouse`, faux), réglable.
- Réglages dans Paramètres → Clavier, section « Défilement ».
- Application : singleton `Pointer` qui règle `naturalScroll` de chaque périphérique par le D-Bus de KWin
  (`org.kde.KWin.InputDevice`) ; KWin l'enregistre dans `kcminputrc`. vinx-shell réapplique le réglage au
  démarrage, à chaque branchement (`deviceAdded`) et à chaque changement de préférences.

## Conséquences

- Non vérifié sur matériel (pas de KWin ici) : à confirmer sur le ThinkPad X13.
- Un choix fait dans les réglages KDE serait écrasé par celui de VinX à l'ouverture de session.
