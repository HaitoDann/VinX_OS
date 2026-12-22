# ADR 0085 — Fichiers au quotidien : arborescence, tri, lecture en arrière-plan

- Statut : accepté (21/12/2026, demande de l'utilisateur après la revue de Fichiers)
- Version : 0.64.0

## Contexte

Fichiers s'ouvrait sur les dossiers cachés, n'avait ni tri ni vue d'ensemble des dossiers,
lisait les dossiers locaux sur le fil de l'interface (gel sur un gros dossier) et rechargeait
toute la liste à chaque changement (sélection et défilement perdus pendant un téléchargement).

## Décision

- **Arborescence** dans la barre latérale : bascule « Emplacements | Arborescence »
  (`files/sidebarTree`). Racines « Dossier personnel » et « Système de fichiers » ; sous-dossiers lus
  à l'ouverture d'un nœud (`FolderModel.subfolders`, dossiers locaux) ; le dossier affiché est déplié
  automatiquement ; dépôt de fichiers sur un nœud = copie ou déplacement.
- **Tri** (bouton de la barre d'outils) : nom, date de modification, taille, type, ordre décroissant
  (`files/sortKey`, `files/sortDescending`) ; dossiers toujours en premier.
- **Éléments cachés** : nombre affiché dans la barre d'état, avec « Afficher » / « Masquer » (Ctrl+H).
- **Barre d'état** : « 54 éléments », taille de la sélection.
- **Recherche** toujours visible dans la barre d'outils (« Rechercher ici »).
- **Lecture locale en arrière-plan** (pool de fils, seule la dernière lecture compte) et
  **mise à jour fine** du modèle (lignes insérées, retirées, modifiées) quand l'ordre est conservé ;
  réinitialisation seulement au changement de dossier. Vaut aussi pour le moteur KIO.
- « Se connecter à un serveur… » devient « Serveur… » dans la barre latérale.

## Conséquences

- Pas de réécriture en Rust : le gain vient de la lecture hors interface et des mises à jour fines.
- Ajouts 0.65.0 : recherche dans les sous-dossiers (`files/searchRecursive`, vrai par défaut ; fil à part,
  1 000 résultats au plus, nom = chemin relatif, rôles `displayName` et `location`) ; épingler fichiers et
  dossiers (favoris de l'ADR 0059 renommés « Épinglés », `isDir` enregistré, glisser sous la liste, Monter/Descendre).
- Non fait : Récents, nouveau look de Fichiers (directions A–F en attente).
- À vérifier sur le portable : arborescence sur un vrai dossier personnel, téléchargement en cours
  (sélection gardée), gros dossiers (KIO).
