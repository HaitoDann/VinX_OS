# ADR 0080 — Icônes Store, Images et Paquets ; Firefox ; fonds dessinés ; ombre des applis tierces

- Statut : accepté (13/12/2026), version 0.60.0
- Maquette : « VinX OS — Maquettes : icônes, Firefox, fonds, applis tierces » (planches 1 à 4)

## Décisions

1. **Icônes sans tuile** (planche 1, famille A) : Store = caddie vert avec étoile (demande de
   l'utilisateur), Images = photo A (cadre bleu, collines vertes, photo blanche derrière), Installeur
   de paquets = colis B sans tuile avec pastille verte de téléchargement. `branding/appicons/`
   `store.svg`, `images.svg`, `installer.svg` ; l'installeur a désormais son identifiant d'icône
   `org.vinx.installer` (il réutilisait celle du Store).
2. **Firefox, billes VinX dans la barre d'onglets** (planche 2 A) : la règle système
   (`policies.json`, statut « default ») est battue par une valeur déjà présente dans le profil.
   vinx-shell écrit donc un bloc géré dans le `user.js` de chaque profil (`gtksync::mergeFirefox`) :
   `widget.gtk.non-native-titlebar-buttons.enabled = false`, `browser.tabs.inTitlebar = 1`.
   La règle de l'ISO passe au statut « user » et ne force plus la barre de titre système.
3. **Fonds d'écran dessinés** (planche 3) : six fonds vectoriels (Vagues, Vagues de nuit, Aurore,
   Brume, Crépuscule, Rubans) générés par `branding/wallpaper/gen_wallpapers.py`, installés par le
   paquet vinx-shell (`/usr/share/wallpapers/VinX-*`, SVG) : ils arrivent avec `vinx-dev`, sans ISO.
   Flous en dégradés radiaux (le moteur SVG de Qt n'a pas de filtres). Paramètres accepte les SVG.
4. **Applications tierces « comme VinX »** (planche 4 B) : la décoration Aurorae VinX gagne une
   ombre douce (marge de 18 px, dégradés) et garde son filet d'un pixel. **Coins du bas : restent
   carrés** — l'application dessine elle-même le bas de sa fenêtre ; les arrondir demanderait un effet
   KWin tiers absent de Debian (refusé : pas de nouveau paquet).

## Non vérifié ici

Rendu réel dans KWin (ombre Aurorae, taille de la zone de redimensionnement), Firefox après
relance, icônes dans le dock réel.

## Révision 0.60.1 (15/12/2026, retours du portable)

- L'ombre Aurorae (marge de 18 px) décalait la barre de titre et les billes (Terminal) : **retirée**,
  décoration de la 0.59. Applications tierces : point 4 rouvert.
- Firefox ignore gtk.css pour ses boutons : billes posées par `chrome/userChrome.css` (bloc géré)
  et `toolkit.legacyUserProfileCustomizations.stylesheets`.
- Fonds Debian : leurs SVG ne s'affichent pas avec Qt ; le PNG est préféré.
