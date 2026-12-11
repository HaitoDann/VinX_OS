# ADR 0079 — Dossiers verts, icône de Fichiers, icônes de code par langage

- Statut : accepté (11/12/2026)
- Maquette : canevas « VinX OS — Maquettes premium », planches 1 ter, 2 ter et 6 quater

## Décision

1. **Dossiers ordinaires en vert VinX pastel** (corps `#D3F3E2`, onglet `#A9E7C8`). Le gris de la
   0.58 était trop pâle sur fond blanc. Pour rester distinct, Téléchargements passe au turquoise
   (`#CDEBEE`, symbole `#0B7285`). Les autres dossiers personnels gardent leur pastel (ADR 0078).
2. **Icône de Fichiers (variante U)** : un grand dossier vert en dégradé, sans tuile.
3. **Icônes de code (variante C)**. Chaque icône montre trois informations :
   - que c'est du code : des lignes de code, dont certaines à la couleur du langage ;
   - le langage : un petit logo, en dessin VinX simplifié ;
   - l'extension, dans une pastille.

   Seize langages sont couverts (`gen_filetypes.py`, `CODE_LANGS`). Les autres formats (XML, YAML,
   TOML, Ruby) gardent l'icône « code ». Pour les fichiers de code, `FileTypeIcon` donne la priorité
   à l'extension sur le type MIME : un `.ts` est aussi reconnu comme une vidéo MPEG-TS, et les `.rs`
   sont mal reconnus. Le thème d'icônes VinX reprend ces icônes sous leurs noms MIME.

## À vérifier avant la 1.0 publique

Les conditions d'utilisation de chaque logo de langage. Ce sont des évocations simplifiées. Pour
Java, une tasse générique remplace le logo d'Oracle.
