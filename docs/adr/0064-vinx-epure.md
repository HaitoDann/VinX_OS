# ADR 0064 — VinX épuré : listes groupées, barre allégée, fond adouci, texte, sombre, en-tête intégré

- **Statut** : accepté (maquettes validées le 04/12/2026 : 1, 2, 3 adouci, 5, 6, 7 ; refusé : 4, dock)
- **Date** : 2026-12-04

## Contexte

L'utilisateur trouvait VinX chargé : bordures partout, barre du haut encombrée, fond très présent,
trop de styles de texte, sombre plat, double en-tête des fenêtres.

## Décisions

1. **Listes groupées** : `SettingsRow` repère ses voisins ; les lignes qui se suivent forment une seule
   surface arrondie (`surfaceGroup`), séparées par un trait fin décalé ; un intitulé ou un autre élément
   commence un nouveau groupe. Toutes les pages de Paramètres en profitent sans modification.
2. **Barre du haut** : plus de filet inférieur ; loupe et vue d'ensemble retirées (Méta, Méta+W) ;
   l'état (Wi-Fi, son, batterie) dans une pilule ; restent les espaces et l'heure.
3. **Fond « VinX Logo » adouci** : logo à 88 % et opacité 0,85 (moins que la maquette, à la demande),
   points plus légers.
5. **Quatre tailles de texte** : légende 12 (xs = sm), texte 13, sous-titre 15, titre 20 ; intitulés
   de section en minuscules grises, sans espacement des lettres (plus de MAJUSCULES « techniques »).
6. **Sombre en trois niveaux** : fond `#0F1211`, fenêtre `#1A1F1D`, panneau `#242A27` ; bordures plus
   discrètes. En clair, panneaux et groupes passent en blanc.
7. **En-tête intégré des fenêtres VinX** : les applications VinX (Paramètres, Fichiers, Store, Mises à
   jour, Moniteur, Calculatrice, Images, Lecteur PDF, Bienvenue, Installer) sont sans décoration KWin
   (`Qt.FramelessWindowHint`) ; `WindowChrome` (Vinx.Controls) dessine les pastilles, une bande de
   déplacement (double-clic : agrandir) et les bords de redimensionnement (`startSystemMove`,
   `startSystemResize`). Réglage de retour : Paramètres → Apparence → « En-tête intégré » (clé
   `windows/integratedTitle`). Les autres applications gardent la décoration VinX (ADR 0024).

## Conséquences

- Une fenêtre sans décoration n'a pas l'ombre de KWin : un contour fin la remplace pour l'instant ;
  une ombre fournie par l'application (KWindowShadow) pourra suivre si le rendu le demande.
- Coins des fenêtres VinX carrés (la décoration arrondissait).
- Non testé sur matériel : déplacement, redimensionnement, magnétisme des bords et double-clic sous KWin.
