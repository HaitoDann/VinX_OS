# ADR 0055 — Icônes des dossiers et fichiers : style « Plat VinX »

- **Statut** : accepté
- **Date** : 2026-11-30

## Contexte

Les icônes du bureau (ADR 0048) reprenaient la tuile des applications, et Fichiers celles du thème
Breeze. L'utilisateur a demandé de les refaire, en particulier les dossiers. Maquette de trois styles
(classique arrondi, plat VinX, papier et encre) : **style B** retenu, pour tous les types.

## Décision

- Onze icônes générées par `branding/filetypes/gen_filetypes.py` (versionnées) : dossier, texte,
  Writer, Calc, présentation, PDF, image, archive, musique, vidéo, autre. Dossier et feuille pleins,
  un aplat de couleur par type, pictogramme blanc ; même famille que les icônes pleines du dock (ADR 0046).
- `Vinx.Controls/FileTypeIcon` choisit l'icône d'après le type MIME, sinon l'extension ; utilisé par le
  bureau et par Fichiers (les images gardent leur miniature).
- Le thème d'icônes « VinX » reprend ces icônes pour les dossiers et les types MIME courants : les
  fenêtres de fichiers des autres applications les montrent aussi.
