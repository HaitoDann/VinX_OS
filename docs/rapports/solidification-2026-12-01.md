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
| A | Capture « Impr. écran » pendant le verrouillage | ⚠️ cas limite, non corrigé | Écran verrouillé et éteint : KWin ne rend pas l'image et `vinx-screenshot --full` attend sans fin. Inaccessible en usage normal (raccourcis globaux inactifs pendant le verrouillage) ; provoqué par un test lancé à distance | — | — | — |

## Domaine F — journaux et démarrage de session (lot 0.42.4)

| Domaine | Élément | État | Cause | Correction | Version | Capture |
|---|---|---|---|---|---|---|
| F | Portail XDG en mode GTK à chaque connexion | ✅ cause vérifiée, relance du portail vérifiée · connexion à revérifier | KWin active `xdg-desktop-portal` dès son démarrage, avant que `vinx-session-inner` ne transmette `XDG_CURRENT_DESKTOP=KDE` : le portail (environnement sans `XDG_CURRENT_DESKTOP`) choisissait GTK « en dernier recours » pour le sélecteur de fichiers, l'impression, les notifications, les réglages (thème des Flatpak)… startplasma transmettait l'environnement avant KWin | `vinx-session-standalone` transmet l'environnement du bureau à systemd et D-Bus avant de lancer KWin ; test `session-fallback` (échoue sans la correction). Après `systemctl --user restart xdg-desktop-portal` : seul Lockdown (absent du portail KDE, comme sous Plasma) reste sur GTK | 0.42.4 | — |
| F | Avertissement QML « KdeTasksBackend: Created graphical object was not placed in the graphics scene » à chaque démarrage | ⚠️ inoffensif, laissé tel quel | Racine `Item` créée sous le `QtObject` de `Tasks.qml`, donc hors scène | Essai en 0.42.4 (racine `QtObject` + propriété par défaut) : **régression**, « Cannot assign to non-existent default property » (ligne 43, `TasksModel`) → dock en mode aperçu, plus de fenêtres ouvertes. Retour à la racine `Item` en 0.42.5 ; journal de 13 h 58 : backend KDE chargé, seul l'avertissement reste | 0.42.5 | — |
| F | « Cannot find "cwd" », « KPtyProcess… SIGHUP » | pas un bogue VinX | Messages de QTermWidget (Terminal VinX lancé depuis le bureau, d'où l'étiquette vinx-shell) | — | — | — |
| F | « The cached device pixel ratio value was stale » | pas un bogue VinX | Message interne de Qt 6.8 avec l'échelle fractionnaire 1,15 | — | — | — |

## Domaine B — session en cours (lot 0.42.6)

Bilan sans gêner la session : aucun service en échec ; Wi-Fi connecté ; son (sortie haut-parleurs,
micro numérique coupé) ; batterie 82 % ; luminosité par PowerDevil ; 1 icône dans la zone de notification.

| Domaine | Élément | État | Cause | Correction | Version | Capture |
|---|---|---|---|---|---|---|
| B | Le redémarrage du bureau ferme les applications ; « vinx-shell : 8,6 Go de mémoire » dans le journal | ✅ cause vérifiée, correction testée ici · à revérifier après installation | Les applications lancées par vinx-shell (dock, recherche) restaient dans le groupe systemd de `vinx-shell.service` (`systemd-cgls` : Firefox, Terminal VinX, bash…). À l'arrêt du service (mise à jour `vinx-dev`, relance après plantage), systemd tuait tout le groupe ; la mémoire de Firefox était comptée au bureau (vinx-shell lui-même : 350 Mo) | `vinxStartDetached` place chaque application dans `app.slice/app-vinx-<programme>-<aléa>.scope` (`StartTransientUnit`, comme Plasma) ; test `app-launch-scope` (vérifie le groupe d'un vrai processus) | 0.42.6 | — |
| B | Interfaces virtuelles (virbr0, ponts tp4-*, vnet*, tailscale) | ✅ pas un bogue | La barre suit la connexion principale de NetworkManager, pas la liste des interfaces | — | — | — |
| B | Workflow « Vérifications » en échec depuis la 0.40.0 | ✅ corrigé | shellcheck refuse `$(( cur $sign step ))` dans `vinx-shellctl` | `if`/`else` explicite | 0.42.6 | — |
