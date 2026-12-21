# ADR 0084 — Dock modulable

- Statut : accepté (21/12/2026, maquette interactive « VinX — Fichiers et dock modulable », onglet 2)
- Version : 0.63.0
- Complète l'ADR 0083 (îlots et masquage), dont le mode îlots devient la disposition « Aux bords ».

## Contexte

Le dock ne savait afficher que les applications, plus le lecteur média et la corbeille en îlots.
L'utilisateur veut un dock entièrement modulable : choisir les blocs, leur ordre et leur
disposition, comme dans les « barres des tâches à éléments » vues ailleurs.

## Décision

- Le dock est une liste ordonnée de **modules**, clé `dock/modules` (QStringList) :
  `launcher` (lanceur : ouvre la recherche), `apps` (applications épinglées et ouvertes),
  `media` (lecture en cours, visible seulement pendant la lecture), `clock` (horloge, clic = agenda),
  `status` (Wi-Fi, son, batterie, clic = centre de contrôle), `downloads`, `trash`, `separator`.
  Noms inconnus et doublons ignorés.
- **Disposition** `dock/layout` : `compact` (un plateau), `islands` (un plateau par module),
  `spread` (« Aux bords » : applications au centre, modules d'avant à gauche de l'écran, d'après à droite)
  et `stretched` (« Barre » : un plateau sur toute la largeur, collé au bas). Dock vertical : toujours compact.
- **Horloge** : `dock/clockStyle` (`time`, `date` par défaut, `analog`) et `dock/clockSeconds`.
- **Reprise** : sans `dock/modules`, l'ancienne clé `dock/islands` décide (vrai → `media, apps, trash`
  en `spread`, soit le dock 0.62 à l'identique ; faux → `apps` en `compact`).
- **Édition** : Paramètres → Dock (disposition, modules avec ← → ✕, « Ajouter un module », style
  de l'horloge, « Réinitialiser ») ; clic droit sur le fond d'un plateau = ouvrir cette page.
  L'édition directement sur le bureau (panneau au-dessus du dock, comme la maquette) est laissée pour
  plus tard : elle demande une fenêtre layer-shell de plus, non vérifiable ici.
- Code : `Dock.qml` (groupes et plateaux), `DockModule.qml` (tous les modules sauf les applications),
  la fenêtre du dock est désormais toujours pleine largeur en bas (masque d'entrée = plateaux).

## Conséquences

- Les applications restent un module à part (agrandissement, menu, liste des fenêtres inchangés) ;
  il ne peut pas être retiré depuis Paramètres.
- Le flou KWin ne couvre que le plateau central (comme les îlots de l'ADR 0083).
- À vérifier sur le portable : masque d'entrée des plateaux, positions des panneaux ouverts depuis le dock
  (agenda, centre de contrôle), barre étirée et zone réservée, dock vertical avec horloge et état.
- Non retenu pour l'instant : météo (pas de source de données), bureaux virtuels, pile de dossier, deux fuseaux.
