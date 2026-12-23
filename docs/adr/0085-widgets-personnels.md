# ADR 0085 — Widgets personnels sur le bureau

Statut : accepté (23/12/2026, 0.64.0). Suite de l'[ADR 0084](0084-vinx-studio.md), étape 2.

## Contexte

VinX Studio dessine des widgets, mais il fallait les ajouter au code de VinX pour les voir sur le bureau.
Les charger directement met un fichier de l'utilisateur, peut-être reçu de quelqu'un d'autre ou écrit par une
IA, dans `vinx-shell` : une boucle ou un plantage y arrête la barre, le dock et le bureau.

## Décision

1. **Un dossier** : `~/.local/share/vinx/widgets/<nom>.qml`, suivi en direct. Le Studio y écrit (« Poser sur
   le bureau »), Paramètres → Bureau et le menu du bureau affichent, masquent et retirent (corbeille).
2. **Sans code, vérifié par le bureau lui-même** : `StudioComponents.js` et `StudioDocument.js` passent dans
   `Vinx.Shell` ; Studio, Paramètres et bureau partagent la même règle (`refusal`). Un fichier modifié à la main
   est donc contrôlé comme les autres.
3. **Le texte du fichier n'est jamais exécuté** : `desktop()` réécrit le QML à partir de l'arbre, avec les seuls
   composants du catalogue et valeurs sûres. Seuls gestionnaires admis : ceux que le Studio écrit pour une
   préférence VinX, comparés au caractère près.
4. **Pas de HTML dans les textes** : `<img src="http…">` irait chercher une image distante. Tout texte
   contenant « < » compte comme du code, dans l'aperçu aussi.
5. **Chacun son cadre** : clé `perso/<nom>` imposée (pas de conflit avec Horloge, Note…), contenu rogné,
   création isolée ; un widget refusé ou en erreur est ignoré et noté dans le journal.
6. **Pause automatique** : un repère (`~/.local/state/vinx/widgets-chargement`) est posé avant le chargement et
   effacé après 10 s. Deux arrêts de suite avant ces 10 s mettent tous les widgets personnels en pause, avec une
   notification, bien avant le bureau de secours (5 arrêts, ADR 0049). Celui-ci étant Plasma, il ne charge
   aucun widget personnel.

## Écarté

- **Un programme séparé par widget** : isolation complète, mais une surface Wayland et ~80 Mio chacun.
- **Autoriser le code avec confirmation** : l'accord d'un jour vaudrait à chaque démarrage. À reprendre avec un
  programme séparé si le besoin apparaît.

## Conséquences

- Un nouveau composant ou une nouvelle source du catalogue devient utilisable sur le bureau : ne rien y mettre
  qui agisse au chargement.
- Une fermeture de session dans les 10 s suivant l'ouverture compte comme un arrêt ; deux de suite mettent les
  widgets en pause à tort, « Réactiver » les remet.
- Non vérifié ici : session réelle sous KWin, déplacement à la souris, deux écrans.
