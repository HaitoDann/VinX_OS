# ADR 0084 — VinX Studio : dessiner des écrans VinX

- Statut : étape 1 réalisée (23/12/2026, version 0.63.0), design à valider sur captures ; étape 2 proposée

## Contexte

Idée de l'utilisateur : dessiner un écran de Paramètres ou un widget en glissant des composants VinX,
et obtenir le QML avec les jetons du thème. Le QML étant du texte, Claude peut aussi le créer ou le
modifier, et le résultat se voit tout de suite.

## Décision

1. **Le texte QML est la seule source de vérité.** Pas de format de projet. Le dessin, la vue QML et un
   programme extérieur modifient le même texte. Ce que le Studio ne sait pas dessiner (fonctions,
   commentaires, composants inconnus) est gardé à sa place (`Document.js`).
2. **L'aperçu est le vrai QML**, chargé par Qt avec les vrais composants `Vinx.Controls`, pas une imitation.
3. **Un catalogue unique** (`Components.js`) décrit les composants, l'inspecteur et l'aide-mémoire donné à
   Claude. Les choix proposés sont des jetons (`Theme.*`) : on ne peut pas sortir de la charte à la souris.
4. **Aucun code exécuté sans accord.** Le QML peut lancer des commandes (`Vinx.System`). L'aperçu ne garde
   que les valeurs sans effet (littéraux, jetons, données connues) ; le reste est signalé et attend
   « Exécuter le code ». L'accord tombe quand un autre programme change le fichier. Un contrôle lié à une
   préférence prend sa valeur par défaut : essayer un écran ne change aucun réglage.
5. **Claude sans compte ni clé dans VinX** : la demande (règles, composants, écran actuel) part par le
   presse-papiers et la réponse revient de même. Claude Code peut modifier le fichier, que le Studio suit,
   et se corriger avec `--guide`, `--check` et `--render`. VinX n'envoie rien lui-même.

## Écarté

- Format propre converti en QML : deux vérités qui divergent, et Claude devrait l'apprendre.
- Appel direct de l'API de Claude : clé à garder, coût et envoi de données. À revoir si le presse-papiers gêne.
- Qt Design Studio : ne connaît pas les composants VinX, lourd à installer.

## Étape 2 (à valider avant de coder)

Poser un widget dessiné sur le bureau : `vinx-shell` chargerait les fichiers d'un dossier de
l'utilisateur (`~/.local/share/vinx/widgets`). Une erreur ou une boucle dans un widget toucherait alors
tout le bureau. Proposition : ne charger que les widgets sans code selon la règle du point 4, un bouton
« Poser sur le bureau » dans le Studio, et aucun widget personnel dans la session de secours.

## Conséquences

- Jusqu'à l'étape 2, un écran s'utilise en l'ajoutant au code (`docs/STUDIO.md`).
- Une modification à la souris remet le fichier en forme (retrait de 4 espaces) ; l'ouvrir ne le change pas.
- Non vérifié ici : glisser-déposer et boîtes de dialogue sous KWin, rendu avec Qt 6.8.
