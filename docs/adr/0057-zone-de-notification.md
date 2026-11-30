# ADR 0057 — Zone de notification (icônes des applications)

- **Statut** : accepté
- **Date** : 2026-11-30

## Contexte

Recette du 30/11/2026 : l'icône de KDE Connect n'apparaissait pas. VinX n'avait aucune zone de
notification : les icônes d'applications (KDE Connect, Nextcloud, Discord, Element…) étaient invisibles,
alors que le service de recensement (org.kde.StatusNotifierWatcher, kded) tourne.

## Décision

- vinx-shell est un **hôte StatusNotifierItem** (`Tray`, norme freedesktop/KDE) : il s'inscrit auprès du
  service de recensement, lit les éléments (titre, état, icône nommée, icône en pixels `IconPixmap`,
  dossier d'icônes propre à l'application), suit leurs changements et masque les éléments « Passive ».
- Barre du haut, à gauche des indicateurs : clic = `Activate`, clic du milieu = `SecondaryActivate`,
  clic droit (ou élément « menu ») = menu de l'application lu en **dbusmenu** (premier niveau), affiché
  avec le menu VinX.
- Tests : `traypixmap.h` (pixels, adresses) et `tray-host`, de bout en bout sur un bus D-Bus de test.
- Le service de recensement reste celui de kded ; il sera repris par vinx-shell à l'étape 3 (ADR 0051).

## Limites

Sous-menus aplatis au premier niveau ; icônes X11 anciennes via xembedsniproxy.
