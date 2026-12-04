# ADR 0065 — Finition du design : fenêtres VinX arrondies et ombrées, listes groupées partout, texte, icônes

- **Statut** : accepté (maquettes validées le 04/12/2026 : 1a, 1b, 1c, 2a ; 2b à revoir sur maquettes
  de variantes ; 2c refusé, l'écran de verrouillage actuel est conservé)
- **Date** : 2026-12-04

## Décisions

1. **Fenêtres VinX à en-tête intégré** (ADR 0064) :
   - **ombre** fournie par l'application à KWin (`KWindowShadow`, `common/windowshadow.h`, KF6
     WindowSystem optionnel) ; retirée quand la fenêtre est agrandie ;
   - **coins arrondis de 12 px** : fenêtre transparente, fond redessiné par `WindowChrome` et contenu
     découpé par un masque arrondi (`OpacityMask` de Qt5Compat, chargé à l'exécution) ; module absent ou
     fenêtre agrandie : coins carrés. Dépendance : `qml6-module-qt5compat-graphicaleffects`.
2. **Listes groupées partout** : la ligne groupée devient un composant commun `Vinx.Controls/ListRow`
   (Paramètres l'utilise via `SettingsRow`) ; appliquée aux réglages et à la liste des mises à jour.
3. **Texte** : les tailles écrites en dur sont ramenées aux quatre tailles du thème (titre, sous-titre,
   texte, légende) ; seuls restent les pictogrammes (emoji, code Bluetooth, lettre de secours).
4. **Icônes d'emplacements pleines** : dossiers (bleu VinX, pictogramme blanc pour Documents,
   Téléchargements, Images, Musique, Vidéos…), dossier personnel, bureau, corbeille et disques en tuiles
   pleines, comme les types de fichiers. Une identité d'icônes propre à VinX sera retravaillée plus tard.

## Conséquences

- Non testé sur matériel : rendu réel de l'ombre et des coins sous KWin (les deux dépendent du
  compositeur et de Qt5Compat), performance du masque sur les grandes fenêtres.
