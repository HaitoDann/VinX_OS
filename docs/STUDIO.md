# VinX Studio

Dessiner une page de Paramètres ou un widget du bureau avec les composants VinX. Le fichier enregistré
est du QML ordinaire, écrit avec les jetons du thème ([ADR 0084](adr/0084-vinx-studio.md)).

## Dessiner

1. **Nouveau** : page de Paramètres ou widget.
2. Glisser un composant sur l'écran (ou double-clic : l'ajouter après la sélection). Un trait vert montre
   où il se posera ; une ligne de réglage accepte un seul contrôle, à droite.
3. Cliquer sur un élément pour le régler à droite. Le glisser pour le déplacer.
4. **Essayer** : les contrôles réagissent vraiment, sans changer aucun réglage de l'ordinateur.
5. **Enregistrer** : un fichier `.qml` (dossier proposé à l'ouverture : `Documents/VinX Studio`).

| Raccourci | Effet |
|---|---|
| Ctrl+Z · Ctrl+Maj+Z | Annuler · rétablir |
| Alt+↑ · Alt+↓ | Déplacer l'élément choisi |
| Ctrl+D · Suppr | Dupliquer · supprimer |
| Échap | Choisir l'élément parent |

**Préférence VinX** : une clé comme `comfort/warm` relie un interrupteur, un curseur ou un choix à
`~/.config/vinx/shell.ini`. Reste à écrire, dans le shell, ce que cette préférence change.

## Avec Claude

- **claude.ai** : bouton **Claude**, décrire la demande, **Copier la demande**, la coller dans Claude, copier
  sa réponse, puis **Coller la réponse**. Ctrl+Z revient en arrière.
- **Claude Code** : enregistrer le fichier, le laisser ouvert dans le Studio et demander la modification.
  L'aperçu suit chaque enregistrement. Commandes utiles à l'assistant :

```bash
vinx-studio --guide
```

```bash
vinx-studio --check mon-ecran.qml
```

```bash
vinx-studio --render image.png mon-ecran.qml
```

Un fichier qui contient du code (fonctions, `onClicked`…) s'affiche sans l'exécuter ; le bouton
« Exécuter le code » l'autorise, à réserver aux fichiers dont on connaît l'origine.

## Utiliser l'écran dans VinX

- **Page** : copier le fichier dans `shell/apps/settings/` (ex. `ConfortPage.qml`), l'ajouter à son
  `CMakeLists.txt`, à `pages` et au contenu de `Main.qml`.
- **Widget** : copier le bloc `Widget { … }` dans `shell/qml/Vinx/Shell/DesktopWidgets.qml`.
- Traduire les nouveaux textes ([TRADUCTION.md](TRADUCTION.md)).

## Ajouter un composant au catalogue

Une entrée dans `components` de `shell/apps/studio/Components.js` : l'inspecteur, l'aide-mémoire et les
tests le prennent en compte.
