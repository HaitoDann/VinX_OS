# ADR 0086 — Éditeur du thème dans VinX Studio

- Statut : **proposé** (24/12/2026) ; design choisi (maquette « Avant / après » avec contrôle de lisibilité),
  architecture à valider avant de coder

## Contexte

VinX Studio dessine des pages et des widgets, mais l'apparence de tout VinX (couleurs, arrondis, espacements,
textes, dock, mouvement) se règle à la main dans `branding/tokens.toml`, puis il faut recompiler. L'utilisateur
veut la régler en voyant le résultat sur de vrais écrans.

Constats dans le code :

- `Theme.qml` est généré à la compilation, avec des valeurs fixes. Seuls quelques réglages changent en marche
  (clair ou sombre, accent, contraste élevé, verre, taille du texte), appliqués par `AppearanceSync`.
- Le Terminal, les applications GTK et les couleurs KDE des applications tierces ont leurs propres copies
  (`vinxtokens.h`, `gtksync.h`, `gen_colorschemes.py`).
- Certains arrondis sont écrits en dur, dont ceux des fenêtres (12) et des barres latérales (10).
- `Theme` est unique par programme : « Avant » et « Après » ne peuvent pas vivre dans la même fenêtre.

## Décision proposée

1. **Un thème est une liste de différences**, pas une copie : un fichier JSON
   (`~/.local/share/vinx/themes/<nom>.json`) qui ne contient que les valeurs modifiées. Une valeur absente suit
   VinX, donc les évolutions du thème officiel continuent d'arriver. `tokens.toml` reste la source du thème officiel.
2. **`Theme.qml` accepte des remplacements** : `gen_theme.py` génère chaque valeur avec son défaut compilé et un
   remplacement facultatif, donné par `AppearanceSync` (préférence `appearance/theme`).
3. **Rien de dangereux dans un thème** : couleurs `#RRGGBB[AA]` et nombres bornés, noms de valeurs connus.
   Tout le reste est ignoré, valeur par valeur ; sans fichier valable, c'est le thème officiel.
4. **Contraste élevé prioritaire** : il remplace toujours les couleurs du thème personnel.
5. **Connexion, verrouillage et mot de passe administrateur gardent le thème officiel** : un thème illisible ne
   doit jamais empêcher d'entrer.
6. **« Essayer 1 min » tenu par `vinx-shell`**, pas par le Studio : le retour arrière a lieu même si le Studio se
   ferme. L'essai n'est écrit que dans le dossier temporaire de session : un redémarrage l'annule aussi.
7. **Aperçu par un programme séparé** : les vrais écrans de VinX, rendus hors écran avec chaque thème, reviennent
   au Studio en images. « Avant » est rendu une fois, « Après » à chaque changement.
8. **Lisibilité calculée** avec la règle de `docs/DESIGN.md` (4,5 pour 1), en clair et en sombre. « Corriger »
   propose la teinte la plus proche qui passe. Un défaut est signalé, il n'empêche pas d'enregistrer.
9. **Devenir le thème officiel** : le Studio exporte les différences au format `tokens.toml`.

## Étapes

| Étape | Contenu | Visible |
|---|---|---|
| 1 | Points 1 à 5 ; arrondis des fenêtres et barres latérales raccordés au thème | Un fichier de thème change le bureau et les applications VinX |
| 2 | Éditeur : aperçu avant / après, réglages, lisibilité, essai d'une minute, export | L'écran de la maquette |
| 3 | Terminal, applications GTK et couleurs KDE | Les applications tierces suivent |

## Écarté

- **Recompiler à chaque essai** : trop long, et impossible sans les outils de développement.
- **Copier tout `tokens.toml` par thème** : chaque thème resterait figé à la version de VinX qui l'a créé.
- **Un thème en QML** : ce serait du code (voir ADR 0085).

## Risques

- Fluidité de l'aperçu (point 7) à mesurer dès le début de l'étape 2. Si elle ne suffit pas, l'aperçu se mettra à
  jour au relâchement du curseur.
- Des thèmes différents peuvent révéler d'autres valeurs écrites en dur ; elles seront raccordées au fil de l'eau.
- Jusqu'à l'étape 3, un thème personnel ne change pas les applications tierces ni le Terminal.
