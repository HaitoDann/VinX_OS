# ADR 0072 — Outils du quotidien : concentration, dispositions, reprise, recherche, présentation

Date : 05/12/2026 · Statut : accepté (maquettes « 7 idées bureautique » du 04/12/2026, validées)

## Contexte

VinX avait les briques (Ne pas déranger, magnétisme KWin, recherche, outil de capture, bulle de
branchement d'écran) mais pas les gestes d'un poste de bureautique : travailler sans être interrompu,
ranger deux ou trois fenêtres côte à côte, retrouver le document de la veille, présenter sur un
projecteur. Contrainte : aucun paquet nouveau, seulement l'interface et le paramétrage.

## Décision

1. **Concentration** : état porté par `ShellState` (`focusUntil`, gardé dans `focus/until`), qui
   s'appuie sur `Notifications.doNotDisturb`. Durées 25 min, 1 h, jusqu'à demain 8 h, sans fin ;
   pilule dans la barre, dock atténué (opacité 0,45, rétabli au survol). Les bulles restent dans
   l'historique ; un résumé « N notifications reçues » s'affiche à la fin. Les bulles urgentes
   (`urgency = 2` : appels, alarmes) passent si `focus/allowUrgent` (par défaut). Plage programmée
   (`focus/schedule`, `focus/from`, `focus/to`) vérifiée chaque minute.
2. **Dispositions** : script KWin `vinxlayouts` (installé dans `share/kwin/scripts`, activé par
   `kwinrc`) : raccourcis « VinX Layout <id> » (moitiés, tiers, quarts, centrer, plein écran) et menu
   « Disposition » au clic droit sur la barre de titre, pour **toutes** les fenêtres. Sous Wayland une
   application ne peut pas se placer elle-même : la grille de la pastille verte (`WindowChrome`)
   appelle le script par `kglobalaccel invokeShortcut` (singleton C++ `WindowLayout`).
3. **Reprendre** : `FileSearch.recentFiles()` / `recentFolders()` lisent `recently-used.xbel` (écrit
   par Qt, GTK, LibreOffice, KDE) ; applications récentes retenues par la recherche (`search/recentApps`).
   Affiché en tête de la recherche vide, au-dessus de la grille d'applications.
4. **Recherche enrichie** : groupes « Meilleur résultat », Actions, Paramètres (19 pages avec
   mots-clés), Fichiers, Applications, Web ; préfixes `>` (commande, sans terminal ou dans le
   Terminal VinX) et `?` (raccourcis et réglages) ; Tab passe au groupe suivant.
5. **Capture** : Impr. écran ouvre la barre de l'outil de capture existant (zone, fenêtre, écran,
   vidéo, minuterie) ; Maj+Impr. écran garde la capture immédiate de tout l'écran.
6. **Aide-mémoire** : panneau du shell (Méta+F1, `vinx-shellctl shortcuts`, « ? » dans la recherche),
   alimenté par `Shortcuts.list()` (choix de l'utilisateur compris) et les raccourcis fixes.
7. **Présentation** : la bulle de branchement d'écran propose le mode (Recopier, Étendre, Projecteur
   seul) et trois interrupteurs (notifications, veille via `org.freedesktop.ScreenSaver.Inhibit`,
   icônes du bureau) puis « Présenter » ; pilule « Présentation » dans la barre ; tout est rétabli
   au débranchement.

## Écarts avec la maquette (assumés)

- **Méta maintenu une seconde** : KWin ne transmet que l'appui bref de Méta seul au shell ; l'aide-mémoire
  passe donc par **Méta+F1**.
- **Dispositions enregistrées sur Méta+1, Méta+2…** : non faites (Méta+1…9 servent déjà aux espaces) ;
  à reprendre si le besoin se confirme.
- **Récents en tête du dossier personnel de Fichiers**, préfixe `@` (contacts) et Espace = aperçu de
  fichier : non faits (pas de carnet d'adresses ; Espace sert à taper).
- La bulle après capture garde « Annoter » et « Ouvrir le dossier » ; la copie est déjà automatique.

## Conséquences

- Nouveaux réglages dans `shell.ini` : `focus/*`, `search/recentApps`.
- Non vérifiés ici (pas de session KWin) : script `vinxlayouts` et menu de la barre de titre,
  inhibition de la veille, Impr. écran et Méta+F1 réels, bulle de projecteur sur matériel.
