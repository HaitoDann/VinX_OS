# ADR 0081 — Fiabilité avant la publication

- Statut : accepté (17/12/2026), version 0.60.2

## Contexte

En 0.60.1, Paramètres ne s'ouvrait plus sur le portable, sans aucun message : le programme installé
chargeait aussi les modules QML du dossier de compilation laissé par `vinx-dev`
(`obj-x86_64-linux-gnu`), et Qt 6.8 refusait l'import « ambigu » de `Vinx.Shell`. Les tests ne le
voyaient pas : ils lancent les programmes depuis le dossier de compilation, jamais tels qu'installés.

## Décisions

1. **Modules du dossier de compilation** : chargés seulement par un programme lancé depuis ce dossier
   (`common/vinxbuildtree.h`), jamais par `/usr/bin`.
2. **Test de démarrage étendu** (`tests/apps-smoke.sh`) : toutes les applications (Calculatrice et
   Images ajoutées), erreurs « is ambiguous » et module manquant comprises ; mode `--installed`
   lancé en CI **après installation du paquet**, dossier de compilation encore présent (le cas réel).
   Il a déjà trouvé une erreur dans Images (panneau d'informations).
3. **Plus d'échec silencieux** : une application VinX dont la fenêtre ne se charge pas quitte, écrit
   l'erreur dans `~/.local/state/vinx/echecs/<application>.log` et affiche une bulle ;
   `vinx-dev rapport` joint ce dossier.
4. **Gel du canal stable** : vers la 1.0, `stable` ne reçoit que des corrections ; le design continue
   sur `main`. Avant chaque passage en stable : recette rapide (`docs/RECETTE.md`, section 0) sur le portable.

## Reste à faire

`qmllint` en CI (d'abord en rapport, puis bloquant quand les avertissements existants seront réglés).
