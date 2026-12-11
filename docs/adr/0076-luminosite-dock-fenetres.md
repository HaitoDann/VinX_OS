# ADR 0076 — Luminosité, dock en verre, fenêtres d'un seul tenant

Date : 11/12/2026 — Statut : accepté (0.56.0)

## Contexte
Maquettes retenues par l'utilisateur : idée 2 (luminosité), point 7 (dock), point 8 (fenêtres).
Idées refusées (ne pas réintroduire) : menus de l'application dans la barre du haut / bureaux hors
de la barre (idée 3), écran de verrouillage flouté (point 10).

## Décision
- **Luminosité** : singleton C++ `Brightness` (System). Lecture de `/sys/class/backlight/<pilote>`
  (pilote de la carte graphique préféré aux interfaces ACPI), relue toutes les 2 s pour suivre les
  touches du clavier ; écriture par logind `Session.SetBrightness` (aucun droit administrateur, aucun
  paquet nouveau). Minimum 2 % depuis le curseur. Module « Luminosité » du centre de contrôle, masqué
  sans rétroéclairage (poste fixe). La bulle des touches reste celle de PowerDevil (Osd.qml).
- **Dock** : l'agrandissement, le séparateur et l'infobulle existaient ; ajout d'un filet clair
  intérieur sur le verre et d'une infobulle en pastille sombre.
- **Fenêtres** : `WindowChrome.controlsLeft` place les pastilles à gauche (fermer, réduire, agrandir,
  12 px) dans la barre latérale ; `FloatingSidebar` dessine la barre latérale flottante (marge 6 px,
  rayon 10). Appliqué à Fichiers, Paramètres, Mises à jour ; filet sous la barre d'outils de Fichiers
  retiré. Les autres applications VinX gardent les pastilles à droite.

## Conséquences
Pas de flou derrière la barre latérale (il faudrait rendre la fenêtre transparente sous elle) : panneau
opaque. Non vérifié ici : logind SetBrightness sur le portable, écran externe (non géré).
