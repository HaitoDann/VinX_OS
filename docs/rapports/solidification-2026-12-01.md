# Solidification sur le portable — 1er décembre 2026

Matériel : ThinkPad X13, écran eDP-1 1920×1200 (échelle 1,15 → 1670×1043 logiques).
Session : « VinX OS (essai sans Plasma) » (`vinx-session --standalone`), KWin Wayland.
Version de départ : vinx-shell 0.42.2.

Légende : ✅ vérifié à l'écran · ❌ bogue ouvert · ⚠️ partiel · non vérifié = pas pu le voir moi-même.

## Domaine A — bugs visuels signalés

| Domaine | Élément | État | Cause | Correction | Version | Capture |
|---|---|---|---|---|---|---|
| A | Coins de l'écran arrondis | ✅ (capture) · à confirmer à l'œil | Corrigé en 0.42.2 (Shape au lieu de Canvas). Journal : « coins arrondis : 4 surface(s) sur eDP-1 » ; KWin liste 4 surfaces 14×14 aux angles ; les 4 arcs noirs sont dans la capture plein écran | — | 0.42.2 | `Capture du 2026-12-01 à 11.32.16.png` (angles agrandis) |
| A | Effet verre : flou | ⚠️ → corrigé | Le flou **fonctionne** (effet `blur` chargé, texte du terminal illisible derrière le centre de contrôle). Barre et dock ne recouvrent que le fond d'écran (zones réservées) : le flou n'y est pas visible, c'est normal. Défaut réel : la zone floutée d'un panneau était calculée pendant l'animation d'entrée (`Translate` +10/−10 inclus par `mapToItem`) → bande nette de 10 px en bas et à gauche | `Popover.publishBlur()` : position finale (`root.mapToItem(null, panel.x, panel.y)`) | 0.42.3 | avant : `Capture du 2026-12-01 à 11.36.07.png` |
| A | Petite icône rose qui flotte | ✅ cause reproduite → corrigé | Effet de lancement de KWin (`startupfeedback`) : Impr. écran (`--full`) et les raccourcis `vinx-shellctl` (emoji, son, luminosité, panneaux) n'ouvrent pas de fenêtre ; sans `StartupNotify=false`, KDE les lance avec indicateur et l'icône reste près du curseur jusqu'au délai. Reproduit par `invokeShortcut FullScreen` | `StartupNotify=false` sur 11 entrées ; test `desktop-startup-notify` | 0.42.3 | avant : `Capture du 2026-12-01 à 11.38.26.png` (icône près du curseur) |
| A | Processus `vinx-screenshot` resté ouvert | ✅ pas un bogue | L'éditeur de capture de 11 h 10 était **réduit** (KWin : minimized=true) : le point sous l'icône du dock est juste | — | — | — |
