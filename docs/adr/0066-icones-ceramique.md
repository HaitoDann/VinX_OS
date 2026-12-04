# ADR 0066 — Icônes « Céramique » : applications VinX sans tuile, fichiers en bandeau

- **Statut** : accepté (choix de l'utilisateur, 04/12/2026) ; Store, Images et Installeur de paquets
  restent à redessiner (aucune proposition retenue)
- **Date** : 2026-12-04
- **Remplace en partie** : ADR 0046 (tuiles pleines des applications VinX), ADR 0055 (fichiers « Plat VinX »)

## Décisions

1. **Applications VinX** : dessins complets « objets » de l'édition Céramique, **sans tuile** (l'icône se
   suffit à elle-même), même lumière et même ombre douce : Paramètres (curseurs), Fichiers (dossiers
   empilés), Mises à jour (flèches circulaires), Terminal (invite « >_ » avec liseré clair, lisible sur
   sombre), Calculatrice (calculette orange), Capture d'écran (cadre de sélection), Moniteur système
   (puce et activité), Bienvenue (logo VinX), Lecteur PDF (feuille au format bandeau, comme les fichiers).
   Fichiers SVG versionnés dans `branding/appicons/` ; utilisés par le dock (`AppStyle.js`) et le thème
   d'icônes VinX (`gen_icons.py`, ART_FOR).
2. **Types de fichiers** : une même feuille céramique pour tous, bandeau coloré en bas avec le pictogramme
   blanc et le sigle au-dessus (TXT, DOC, XLS, PPT, PDF, JPG, MP3, MP4, ZIP, CODE, DEB). Couleurs
   distinctes par type ; paquets .deb au **rouge Debian** `#D70A53`. Nouveaux types : code et paquet
   Debian. Généré par `branding/filetypes/gen_filetypes.py` ; dossier inchangé.
3. Pas de filtre SVG (ombres dessinées) ni de `clipPath` : rendu identique dans Qt SVG et librsvg.
