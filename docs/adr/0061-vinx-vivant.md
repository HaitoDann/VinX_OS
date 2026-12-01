# ADR 0061 — VinX vivant : arrivée, lanceur, espaces et Alt+Tab glissés, bulles, jauges, verre

- **Statut** : accepté (maquettes animées validées le 01/12/2026, inspirées d'une vidéo de LunariaOS :
  1, 2 (A), 7, A avec Alt+Tab, C, D ; refusés : icônes aimantées, verrouillage personnalisable, météo,
  fenêtre qui se brise, coins actifs)
- **Date** : 2026-12-01

## Décisions

1. **Arrivée sur le bureau**, une fois par session (`Session.firstArrival()`, marque dans
   `$XDG_RUNTIME_DIR`) : voile sombre percé d'un disque qui s'ouvre depuis le logo, halo d'accent, puis
   la barre descend et le dock monte. Pas rejouée après une relance de vinx-shell.
2. **Recherche qui devient lanceur** (option A) : Méta ouvre la barre ; sans saisie, au bout de 0,38 s
   (ou avec ↓), elle s'élargit avec un rebond et s'ouvre en grille d'applications par catégorie
   (Toutes, Bureautique, Internet, Multimédia, Jeux, Outils, d'après `Categories=` des .desktop).
   Flèches dans la grille, Tab change de catégorie, taper revient aux résultats.
3. **Espaces glissés** : effet `slide` de KWin activé (kwinrc de la session) ; le nom de l'espace
   s'affiche déjà (ADR 0044).
4. **Alt+Tab VinX** : paquet de sélecteur KWin `org.vinx.switcher` (`shell/kwin/tabbox`), bande
   d'aperçus en verre, cadre d'accent qui glisse avec rebond ; couleurs lues dans les préférences VinX.
   La vue (`SwitcherView.qml`) est testée sans KWin avec un modèle d'exemple.
5. **Bulles vivantes** : arrivée par la droite avec rebond, pile (les anciennes reculent derrière la
   dernière, contenu masqué), dépliée au survol, fermeture en poussant la bulle vers la droite.
6. **Jauges son et luminosité** : remplissage amorti, pourcentage qui défile, haut-parleur dont les
   ondes suivent le volume, soleil qui tourne avec la luminosité ; jauge en bas au-dessus du dock (A).
7. **Effet verre** (Paramètres → Apparence, désactivé par défaut) : surfaces du shell translucides ; flou
   de KWin (`KWindowEffects`, KF6 WindowSystem, optionnel à la compilation) derrière la barre, le dock
   et le panneau ouvert. Les bulles sont translucides sans flou.

Toutes les animations respectent « Réduire les animations ».

## Conséquences

- Dépendance de construction : `libkf6windowsystem-dev` (flou). Elle reste liée à KWin, qui est
  gardé jusqu'à l'étape 5 de l'ADR 0051.
- Non testé sur matériel : sélecteur Alt+Tab dans KWin (API `TabBoxSwitcher` de KWin 6, aperçus
  `WindowThumbnail`), flou réel, fluidité de l'arrivée et du lanceur, balayage des bulles au pavé
  tactile.

## Retours du portable (0.42.0)

- **Arrivée rejouée au déverrouillage** : vinx-shell écoute `org.freedesktop.ScreenSaver.ActiveChanged`
  (kscreenlocker) ; le bureau se cache pendant le verrouillage et l'animation repart au retour.
- **Jauge** : à sa première apparition, elle part de zéro et se remplit jusqu'à la valeur.
- **Verre** plus marqué (opacité 0,55 en sombre, 0,6 en clair) ; catégorie active du lanceur lisible
  (encre de l'accent).
- **Coins de l'écran arrondis** (option B des coins, activés par défaut, Paramètres → Apparence) :
  quatre surfaces layer-shell de 14 px par écran, sans clic.
- **Nettoyage** : applications KDE en double masquées en session VinX (Aide, Éditeur de menus,
  KDE Connect, KFind, Konqueror, KWalletManager, KCalc, Ark, KWrite, Bienvenue Plasma…) ;
  « Installer le système » seulement sur la clé USB ; `vinx-dev nettoyage` (liste, confirmation)
  retire les paquets correspondants sans cascade (tout le reste marqué « manuel »), et le même retrait
  est fait dans l'ISO (crochet 0930-vinx-nettoyage).
