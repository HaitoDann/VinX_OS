# ADR 0077 — Décisions design pour la 1.0 : boutons, habillage, symboles

- Statut : accepté (11/12/2026)
- Maquette : canevas « VinX OS — Décisions design pour la 1.0 » (planches 3 à 6)

## Contexte

Avant la 1.0, VinX devait paraître cohérent d'une application à l'autre. Il restait quatre écarts :

- Firefox et les applications GTK dessinent leurs propres boutons de fenêtre. L'ancienne décoration à billes ajoutait une barre au-dessus de la leur.
- Les boutons n'étaient pas au même endroit selon la fenêtre : à gauche dans les applications VinX (0.56), à droite ailleurs.
- Les applications tierces gardaient un schéma de couleurs beige qui datait d'avant l'ADR 0074.
- Les petites icônes système mélangeaient Breeze et VinX.

## Décision

Choix de l'utilisateur : 3C, 4C, 5B et 6B.

1. **Billes dans la barre de l'application (3C).** Le `gtk.css` généré par VinX (`gtksync::css`) redessine les boutons des barres GTK 3 et libadwaita en billes VinX de 14 px :
   - les sélecteurs visés sont `button.titlebutton` et `windowcontrols > button` ;
   - le pictogramme n'apparaît qu'au survol, et les billes deviennent grises quand la fenêtre est inactive ;
   - Firefox suit, car il utilise les boutons du thème GTK ;
   - aucune barre n'est ajoutée.
2. **Une seule règle (4C) : réduire, agrandir, fermer, à droite, partout.**
   - Le `kwinrc` livré passe à `ButtonsOnRight=IAX`.
   - GTK utilise `gtk-decoration-layout=:minimize,maximize,close`, dans `/etc` et dans le fichier écrit par la session.
   - Fichiers, Paramètres et Mises à jour n'utilisent plus `controlsLeft`.
   - La barre latérale flottante de l'ADR 0076 est conservée et démarre presque en haut (`topInset` 18).
3. **Gris VinX neutres (5B).**
   - `shell/tools/gen_colorschemes.py` régénère `VinXLight.colors` et `VinXDark.colors` depuis `tokens.toml` (surface_window, surface_group, surface_sunken, text).
   - L'accent n'apparaît que sur la sélection et le focus.
   - Côté GTK, le `gtk.css` définit les mêmes surfaces (`window_bg_color`, `view_bg_color`, `headerbar_bg_color`…).
4. **Symboles « VinX Trait » (6B).** Le thème d'icônes VinX gagne `symbolic/actions` et `symbolic/status`, de 16 à 32 px :
   - ce sont les pictogrammes de `branding/icons` (trait de 1,8 px, extrémités rondes) sous leurs noms freedesktop ;
   - ils sont colorés par `ColorScheme-Text`, ce qui les fait suivre le thème clair ou sombre ;
   - Breeze reste en relais pour les noms absents et pour les noms `-symbolic` de GTK, qui recolore par remplissage et abîmerait des icônes au trait.

## Conséquences

- Le `gtk.css` reçoit un bloc de couleurs délimité, placé à la fin et remplacé à chaque changement de thème ou d'accent ; le reste du fichier (règles de KDE, billes de vinx-window-theme, ajouts personnels) est conservé (0.57.1).
- Certaines applications ne suivront pas :
  - Chrome et les applications Electron dessinent parfois leurs boutons eux-mêmes ;
  - les applications Qt tierces gardent la décoration KWin (Breeze) avec la même règle de position.
- Non testé ici : le rendu réel dans Firefox, GTK 3 et libadwaita, et la recoloration des symboles par KDE. À vérifier sur le portable.
- Le schéma Qt ne suit pas encore la couleur d'accent choisie (vert par défaut).
