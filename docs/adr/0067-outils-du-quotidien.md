# ADR 0067 — Outils du quotidien

- Statut : accepté (04/12/2026, maquette « Outils du quotidien » validée en entier)
- Contexte : retour d'usage — des gestes courants (décompresser un zip, convertir en PDF, réduire des
  photos pour un e-mail, renommer une série, faire de la place) obligeaient à ouvrir une autre
  application ou un terminal.

## Décision

Six outils intégrés, sans nouvelle dépendance lourde :

1. **Convertir en PDF** (Fichiers, menu du bureau) : documents bureautiques avec LibreOffice
   en mode `--headless` (profil séparé dans /tmp pour fonctionner même si LibreOffice est ouvert) ;
   photos réunies dans un seul PDF A4 (une page par photo, orientée comme elle) avec `QPdfWriter`.
   Le PDF apparaît à côté, sélectionné, avec un bandeau « Ouvrir ».
2. **Réduire ou convertir des images** : copies « -réduite » (1920, 1280, 800 px ; garder, JPG, PNG,
   WebP), orientation EXIF appliquée, transparence aplatie sur blanc en JPG. Les originaux ne sont
   jamais modifiés.
3. **Renommer plusieurs fichiers** : F2 sur une sélection ouvre une fenêtre (Numéroter, Remplacer,
   Ajouter ; date de prise de vue lue dans l'en-tête EXIF, sinon date de modification) avec aperçu.
   Renommage en deux temps (noms provisoires) pour les permutations ; Ctrl+Z annule le dernier lot.
4. **Envoyer par e-mail** : Thunderbird `-compose attachment=…` si c'est le client par défaut, sinon
   `xdg-email --attach`. Au-delà de 8 Mo de photos, proposition de copies réduites d'abord.
5. **Paramètres → Stockage** : barre d'occupation par catégorie et suggestions avec la place gagnée
   (corbeille, téléchargements de plus de 3 mois, doublons par taille puis SHA-1, fichiers de plus de
   500 Mo, cache APT et runtimes Flatpak inutilisés via `vinx-admin clean-cache`). Tout passe par la
   corbeille (`gio trash`) après affichage de la liste. Bulle (une par jour) sous 10 % d'espace libre.
6. **Lecteur de musique** : singleton `Media` (MPRIS sur le bus de session) ; carte dans le centre de
   contrôle, indicateur ♪ dans la pilule d'état. Touches multimédia : `vinx-shellctl media`, les
   raccourcis du contrôleur de plasmashell (absent de la session) sont libérés.

Le code commun est testé : `fileops_tools.h` (noms, dates, commandes), `storagescan.h`, `Media::parseMetadata`.
`vinx-files --tool pdf|reduce|rename|mail FICHIERS…` lance un outil sur des fichiers (menu du bureau).

## Conséquences

- Non vérifié sur matériel : conversion LibreOffice réelle, Thunderbird, touches multimédia avec
  KWin/kglobalaccel, lecteurs MPRIS réels (Spotify, Firefox), `pkexec vinx-admin clean-cache`.
- L'analyse du disque lit tout le dossier personnel (hors dossiers cachés) : quelques secondes à la
  première ouverture de la page.
