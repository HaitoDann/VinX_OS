# ADR 0070 — Icônes de dossiers : une couleur par dossier personnel

Date : 04/12/2026 · Statut : accepté (variante C de la maquette « Icônes de dossiers »)

## Contexte

Tous les dossiers avaient la même icône bleue : Documents, Images ou Téléchargements ne se
distinguaient pas d'un coup d'œil. Cinq variantes ont été proposées (vert VinX, gris + repère,
une couleur par dossier, dossier « papier », contour).

## Décision

Variante C : le dossier ordinaire reste bleu ; les dossiers personnels ont leur couleur et un repère
blanc — Documents bleu (lignes), Images corail (paysage), Musique ambre (note), Téléchargements
turquoise (flèche), Vidéos framboise (lecture). Fichiers `branding/filetypes/folder-*.svg`, dessinés
à la main. `FileTypeIcon` les choisit d'après le nom du dossier (noms XDG français et anglais, où
qu'il soit) ; le thème d'icônes VinX les fournit sous les noms freedesktop (`folder-documents`…).

## Conséquences

- Un dossier « Images » d'un projet reçoit aussi le repère Images (choix assumé : simple et prévisible).
- Barre latérale de Fichiers (0.49.3, maquette 8) : pastilles de 22 px aux mêmes couleurs
  (Dossier personnel à l'accent, autres emplacements en gris).
