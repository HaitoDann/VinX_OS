# ADR 0053 — Étape 2 sans KDE : session VinX autonome, sans Plasma

- **Statut** : accepté — **en service depuis le 30/11/2026** (vinx-shell 0.37.0) : « VinX OS » démarre sans Plasma
- **Date** : 2026-11-25

## Contexte

Étape 2 de l'ADR 0051. `vinx-session` lançait `startplasma-wayland`, qui démarre KWin, les services
de Plasma (ksmserver, kded6, kactivitymanagerd, baloo, plasmashell masqué…) et réécrit des réglages
KDE. Choix de l'utilisateur (25/11/2026) : essai **à côté** de la session actuelle, puis bascule ;
**secours = bureau Plasma** pendant la transition ; `XDG_CURRENT_DESKTOP=KDE` conservé pour l'instant.
L'inventaire réel du portable n'a pas encore été fait : la session part de ce que Plasma 6.3 démarre.

## Décision

- Nouvelle entrée de connexion `vinx-standalone.desktop` → `vinx-session --standalone`. Même lanceur et
  mêmes réglages que « VinX OS » (ADR 0049), mais au lieu de startplasma :
  `vinx-session-standalone` lance **KWin** (`kwin_wayland_wrapper --xwayland
  --exit-with-session=vinx-session-inner`).
- `vinx-session-inner` transmet l'environnement à systemd et D-Bus, démarre **`vinx-session.target`**,
  puis attend : quand la cible s'arrête, KWin et la session se terminent.
- `vinx-session.target` (systemd utilisateur) : `vinx-shell.service` (relance automatique ; après 5
  plantages en 2 min, bureau Plasma de secours), applications au démarrage (`xdg-desktop-autostart.target`,
  dont l'agent polkit VinX) et, **provisoirement**, les services KDE `plasma-kcminit`, `plasma-kded6`,
  `plasma-powerdevil`, `plasma-xdg-desktop-portal-kde`, `plasma-kglobalaccel` (ignorés s'ils manquent).
- Plus de ksmserver : la fermeture de session passe par logind (déjà le cas dans VinX) ; pas de
  restauration des applications de la session précédente.
- Pas démarrés : plasmashell, ksmserver, kactivitymanagerd, baloo, xembedsniproxy, gmenudbusmenuproxy.

## Conséquences et points à vérifier (docs/RECETTE.md, « Session sans Plasma »)

Démarrage plus court, plus de réglages KDE réécrits. Risques connus : icônes X11 de la zone de
notification (xembedsniproxy) et menus globaux des applications GTK (gmenudbusmenuproxy) absents ;
applications non restaurées à l'ouverture. Bascule par défaut seulement après la recette sur le portable.

## Mise à jour du 26/11/2026 (inventaire réel du portable)

- `plasma-kglobalaccel` n'existe pas : les raccourcis globaux sont dans KWin (`org.kde.kglobalaccel`).
- Ajoutés à la cible pour un essai à l'identique : `plasma-kaccess`, `plasma-xembedsniproxy`,
  `plasma-gmenudbusmenuproxy`.
- Modules kded actifs relevés : networkmanagement, bluedevil, statusnotifierwatcher, appmenu, keyboard,
  audioshortcutsservice, gtkconfig, smbwatcher, devicenotifications, freespacenotifier… (à remplacer à
  l'étape 3). `gtkconfig` est désactivé en session VinX (il écrasait les réglages GTK de l'ADR 0052).
- Le notificateur de Discover est masqué en session VinX (mises à jour annoncées par VinX).

## Bascule du 30/11/2026

Recette sur le portable : tout fonctionne (clavier, couvercle et veille, verrouillage, capture, énergie,
Firefox, zone de notification et Bluetooth ajoutés par les ADR 0056 et 0057, partage d'écran).
`vinx.desktop` lance désormais `vinx-session --standalone` ; l'entrée « essai » est masquée (gardée
pour l'écran de connexion qui s'en souvient). Le démarrage par startplasma reste dans `vinx-session`
(sans `--standalone`) pour revenir en arrière si besoin ; le secours reste le bureau Plasma.
