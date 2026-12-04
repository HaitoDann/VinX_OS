# ADR 0069 — Nouveau look : coins sans masque, ombre et filet, Fichiers allégé

Date : 04/12/2026 · Statut : accepté (points 1 à 5 de la maquette « Nouveau look VinX »)

## Contexte

Les coins arrondis par OpacityMask (ADR 0065) donnaient un cadre noir sur le ThinkPad X13 et sont
désactivés depuis la 0.48.3. Les fenêtres VinX claires se confondaient avec Firefox ou le bureau,
et Fichiers était dense (icônes de 52 px aux sigles illisibles, barre d'outils chargée).

## Décision

1. **Coins sans masque** : `WindowChrome.roundContent: true` rend la fenêtre transparente et dessine
   un fond arrondi (12 px) ; chaque zone de l'application qui touche un coin porte elle-même le rayon
   `chrome.radius` (0 si agrandie ou coins carrés). Aucun calque ni effet graphique. Activé
   application par application, une fois ses bords adaptés (Fichiers dans la 0.49.0). Préférence
   `windows/roundedCorners=false` ou option `--square-corners` pour revenir aux coins carrés.
2. **Ombre et filet** : ombre KWindowShadow portée de 40 px, profonde et décalée pour la fenêtre
   active, courte pour les inactives ; filet d'un pixel (`#06130D` à 14 % / 10 %).
3. **Icônes à 64 px** dans Fichiers, noms en 12 px sur deux lignes, curseur « Taille » (48-128 px,
   `files/iconSize`).
4. **Barre d'outils allégée** : loupe (champ ouvert au clic ou Ctrl+F, refermé vide), vues en deux
   icônes, séparateur avant les pastilles.
5. **Barre latérale** : sélection en pilule verte douce, espace disque en barre (rouge > 90 %).

Le point 6 (barre du haut : bureaux en chiffres) n'est pas retenu pour l'instant.

## Conséquences

- Les autres applications gardent des coins carrés tant que leurs bords ne sont pas adaptés.
- Non vérifié sur matériel réel : rendu des coins transparents et de l'ombre sous KWin (X13).

## Suivi (0.49.2)

Coins étendus à toutes les applications à en-tête intégré sauf la visionneuse d'images, grâce au
composant `Vinx.Controls/CornerFill` (fond plein dont seuls les coins choisis sont arrondis).
`--corners` force les coins en rendu hors écran pour les captures de vérification.
