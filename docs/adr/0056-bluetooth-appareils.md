# ADR 0056 — Bluetooth : recherche, association et connexion des appareils

- **Statut** : accepté
- **Date** : 2026-11-30

## Contexte

Recette du 30/11/2026 : le Bluetooth s'allumait, mais aucune interface ne permettait de chercher et
connecter un casque ou une souris (dans les deux sessions). La page de KDE n'est plus accessible.

## Décision

- Le singleton `Bluetooth` lit les appareils de BlueZ (`GetManagedObjects`, analyse testée `btparse.h`),
  lance et arrête la recherche, associe (`Pair`, puis « de confiance »), connecte, déconnecte et oublie.
  L'association passe par l'agent Bluetooth de la session (bluedevil, kded), présent dans les deux
  sessions ; en session VinX, c'est l'agent de vinx-shell depuis la 0.43 (ADR 0062).
- Paramètres → **Bluetooth** : interrupteur, « Mes appareils » (connecter, déconnecter, oublier),
  « Ajouter un appareil » (recherche, associer). Centre de contrôle : « Appareils Bluetooth… ».
- `VINX_BLUETOOTH_DEMO=1` : appareils d'exemple pour les captures.
