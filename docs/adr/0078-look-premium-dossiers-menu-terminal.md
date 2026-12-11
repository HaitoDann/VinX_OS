# ADR 0078 — Look premium : dossiers, menu VinX, Terminal, animations et sons

- Statut : accepté (11/12/2026)
- Maquette : canevas « VinX OS — Maquettes premium » (planches 2, 3, 4 et 7)

## Décision

Choix de l'utilisateur : 2E, 3B avec boutons pastel, 4B et 7.

1. **Dossiers « pastels par type » (2E).** `branding/filetypes/gen_filetypes.py` dessine les dossiers :
   - le dossier ordinaire est gris VinX doux ;
   - les dossiers personnels reçoivent un pastel et un symbole de la couleur du type : Documents bleu, Images pêche, Musique jaune, Téléchargements vert, Vidéos rose, Bureau gris ;
   - le thème d'icônes reprend les mêmes dessins ;
   - les éléments cachés (nom en « . ») sont atténués à 45 % (`FileTypeIcon`).
2. **Menu VinX (3B).** `SystemMenu.qml` remplace la liste simple. Il contient :
   - un en-tête avec l'initiale, le nom, l'ordinateur et la version ;
   - « À propos », « Mises à jour » (avec une pastille indiquant le nombre), Paramètres, Store, et « Forcer à quitter… », qui ouvre le Moniteur ;
   - cinq actions d'alimentation en ronds pastel, chacune avec sa couleur : bleu pour Verrouiller (la sécurité), bleu canard pour Veille, ambre pour Déconnexion, vert pour Redémarrer, rouge pour Éteindre.
3. **Terminal (4B).**
   - Les onglets deviennent des pastilles ; l'onglet actif porte un point de la couleur d'accent.
   - Un fil d'Ariane cliquable apparaît sous les onglets. Le bouton « Parent » équivaut à `cd ..`. La branche git est affichée à droite.
   - Le fond passe à « VinX Nuit » (`#121816`) et les marges s'élargissent.
   - L'arborescence est masquée par défaut et s'affiche avec Ctrl+Maj+B.
   - Avec bash, le Terminal lit `/usr/share/vinx/terminal/bashrc` au lieu de `~/.bashrc`, qui est chargé en premier. Ce fichier ajoute l'invite VinX (utilisateur à l'accent, dossier en bleu, branche, flèche verte ou rouge selon le résultat de la dernière commande) et les couleurs de `ls`, `grep`, `diff`, `ip`, `gcc` et `man`.
   - `VINX_KEEP_PROMPT=1` permet de garder son invite.
4. **Animations (7).** La session règle KWin (`vinx-window-theme --reconfigure`, et `/etc/xdg/kwinrc` pour les nouvelles installations) :
   - effet `scale` (0,90 → 1) à l'ouverture et à la fermeture, à la place de `fade` ;
   - effet `squash` pour la réduction.
5. **Sons (7).** Quatre sons synthétisés par `branding/sounds/gen_sounds.py`, sans source extérieure : ouverture de session (une fois par session), notification, capture d'écran, branchement du chargeur.
   - Ils sont joués par `pw-play`, à défaut par `paplay`.
   - Ils se désactivent dans Paramètres → Son → « Sons du système ».
   - Ils sont muets en Concentration, Jeu, Présentation et Ne pas déranger.

## Limites

- Bash ne colore pas la ligne en cours de frappe sans module supplémentaire (ble.sh, absent de Debian). La coloration porte donc sur l'invite et sur la sortie des commandes.
- La réduction vers le dock suppose que KWin connaisse la position de l'icône. Sinon, `squash` vise le bas de l'écran.
- Le rendu des effets KWin, les sons réels et le Terminal (QTermWidget, compilé en CI seulement) ne sont pas vérifiés ici.

## En attente

Planches 1 bis (icône Fichiers), 5 bis (fonds « Rubans ») et 6 bis (icônes de code).
