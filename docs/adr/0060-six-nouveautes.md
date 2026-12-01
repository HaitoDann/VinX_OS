# ADR 0060 — Historique des notifications, raccourcis, emoji, aperçu rapide, agenda, enregistrement d'écran

- **Statut** : accepté (maquettes validées le 01/12/2026 : 1 A, 2, 3, 4, 5 C, 6)
- **Date** : 2026-12-01

## Décisions

1. **Historique des notifications** (option A, dans le panneau de l'horloge) : gardé 7 jours dans
   `~/.local/state/vinx/notifications.json` (300 au plus), classé par jour puis par application, avec une
   recherche. Les boutons d'action ne sont pas restaurés après un redémarrage (l'application qui les
   proposait n'écoute plus).
2. **Raccourcis modifiables** (Paramètres → Clavier) : catalogue `shortcutdefs.h` (bureau, capture,
   fenêtres, applications). Le choix est enregistré dans `shell.ini [shortcuts]`, appliqué tout de suite par
   kglobalaccel (`setForeignShortcutKeys`) et réappliqué à chaque connexion par `vinx-session-setup`
   (qui écrit sinon les valeurs par défaut). Les conflits sont signalés avant d'enregistrer. Raccourcis personnels :
   `~/.local/share/applications/vinx-shortcut-N.desktop`. Nouveaux par défaut : Méta+E (Fichiers),
   Ctrl+Alt+T (Terminal), Méta+. (emoji), Méta+Maj+R (enregistrement).
3. **Sélecteur d'emoji** (Méta+.) : panneau du shell, environ 460 emoji avec mots-clés français, accents
   ignorés à la recherche, récents. L'emoji est copié, puis collé par `wtype` s'il est installé ;
   sinon une bulle invite à faire Ctrl+V (KWin ne propose pas d'entrée clavier simulée simple).
4. **Aperçu rapide** (Espace dans Fichiers) : images, PDF (QtPdf, pages), texte ; autres types : icône
   et type. Flèches : fichier voisin ; Entrée : ouvrir avec l'application par défaut.
5. **Agenda** (option C) : rendez-vous sous le calendrier (jour choisi, ajout rapide), widget
   « Prochains rendez-vous », bulle 10 minutes avant. Agendas abonnés en **lecture seule** par adresse
   iCal (Paramètres → Agenda, relus toutes les 30 min, copie locale hors ligne) ; rendez-vous locaux dans
   `~/.local/share/vinx/agenda.ics`. Analyseur `icsparse.h` (testé) : journée entière, fuseaux,
   répétitions quotidiennes, hebdomadaires, mensuelles, annuelles, exclusions. Modifier un agenda Google ou
   Nextcloud (CalDAV) : plus tard.
6. **Enregistrement de l'écran** : dans l'outil de capture (Photo / Vidéo) ou Méta+Maj+R ; zone, fenêtre ou
   écran, micro et son de l'ordinateur au choix. Portail ScreenCast (le système demande quel écran ou
   quelle fenêtre), flux PipeWire enregistré par `gst-launch-1.0` en **WebM (VP8 + Opus)** dans Vidéos :
   greffons GStreamer « good » et « base », sans brevet (le MP4/H.264 demanderait des greffons supplémentaires).
   La barre affiche un point rouge, la durée et « Arrêter » (service D-Bus `org.vinx.Recorder`) ;
   un second Méta+Maj+R arrête aussi.

## Conséquences

- Dépendances recommandées : `gstreamer1.0-tools`, `gstreamer1.0-pipewire`, `gstreamer1.0-plugins-good`,
  `gstreamer1.0-plugins-base`, `fonts-noto-color-emoji` (aussi dans l'ISO).
- Non testé sur matériel : application des raccourcis par kglobalaccel en cours de session, collage
  automatique de l'emoji, enregistrement réel (portail, fluidité, son, recadrage d'une zone sur écran HiDPI),
  lecture d'un vrai agenda Google ou Nextcloud.
