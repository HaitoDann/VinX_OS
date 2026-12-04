# ADR 0071 — Mouvement, typographie et écrans de première impression

Date : 05/12/2026 · Statut : accepté (maquettes 12, 13 et 14 du 04/12/2026)

## Contexte

Après les coins, l'ombre et les icônes (ADR 0069, 0070), restaient trois écarts avec un rendu
« premium » : des animations hétérogènes (jusqu'à 320 ms, glissement en diagonale hérité du
biseau), une hiérarchie de texte trop plate (titres 20 px, descriptions 12 px pâles) et des écrans
de démarrage moins soignés que le bureau.

## Décision

1. **Mouvement** : une courbe (OutCubic), 150 ms pour menus et panneaux (glissement de 8 px + fondu),
   effet KWin « scale » pour l'ouverture et la fermeture des fenêtres (`scaleEnabled`, `fadeEnabled=false`),
   dock : montée de 4 px au survol et rebond unique au lancement. `Theme.reduceMotion` coupe tout.
2. **Typographie** : nouveaux jetons `fsTitle` 26, `fsHeading` 17, `fsRow` 14 ; `ListRow` (toutes les
   applications) passe à intitulé 14 medium et description 13, rangées plus aérées ; titres de page
   et de groupe de Paramètres à la nouvelle échelle.
3. **Première impression** : thème GRUB `vinx` du système installé (fond encre, logo, entrée choisie en
   pilule verte, IBM Plex Sans en `.pf2` produites par `grub-mkfont` dans le crochet 0926 ; non activé
   si la police ou l'outil manquent) ; Bienvenue en carte par étape sur fond à points avec
   « Étape N sur 4 » ; l'écran Plymouth existant correspond déjà à la maquette (logo + fine barre).

## Conséquences

- Les autres applications gardent leurs titres actuels (20 px) tant qu'elles ne sont pas reprises.
- Le menu GRUB du **live** garde le fond clair (live-build) ; seul le système installé change.
- Non vérifiés ici : effet « scale » et rebond du dock sous KWin, rendu du thème GRUB au démarrage
  (à voir sur une ISO reconstruite, puis `sudo update-grub` sur une installation existante).
