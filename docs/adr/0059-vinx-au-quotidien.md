# ADR 0059 — VinX au quotidien : applications par défaut, Fichiers enrichi, sécurité automatique

- **Statut** : accepté (maquettes validées le 30/11/2026 : 1 à 6, option A pour la sécurité)
- **Date** : 2026-11-30

## Contexte

Bilan « qu'est-ce qui manque pour un usage quotidien simple » : six manques relevés, présentés en
maquettes et validés par l'utilisateur.

## Décisions

1. **Applications par défaut** (Paramètres → Système) : 7 catégories (navigateur, messagerie, documents,
   tableurs, PDF, images, vidéos et musique). Écriture standard freedesktop dans `~/.config/mimeapps.list`
   (et `kde-mimeapps.list` s'il existe, lu avant par la session KDE). Code : `mimeapps.h` (testé),
   singleton `DefaultApps`.
2. **« Ouvrir avec… »** dans Fichiers : application par défaut, trois autres en raccourci, « Autre
   application… » ouvre une liste avec « Toujours utiliser pour ce type ». Type lu par l'extension d'abord.
3. **Propriétés** (Alt+Entrée) : type, taille (dossier calculé en arrière-plan), emplacement copiable,
   dates, application d'ouverture modifiable, lecture seule.
4. **Favoris** dans la barre latérale de Fichiers (clic droit sur un dossier ; `files/favorites`).
5. **Réseau et téléphones** sans KDE par **gvfs** piloté par la commande `gio` (GLib, déjà présente) :
   - téléphones (MTP, appareils photo, iPhone) dans « Appareils » ; partages montés et machines annoncées
     sur le réseau local dans « Réseau » ; « Se connecter à un serveur… » (smb, sftp, ftp, WebDAV,
     adresse Windows `\\nas\partage` acceptée) ;
   - montage par `gio mount`, puis navigation dans le dossier local que gvfs expose
     (`/run/user/UID/gvfs/…`) : Fichiers reste un gestionnaire de fichiers locaux (ADR 0054) ;
   - mot de passe demandé seulement si le serveur l'exige ; **les adresses sont retenues, pas les
     mots de passe** (`gio mount` en ligne de commande ne sait pas les confier au trousseau).
   Analyseurs testés : `apps/files/gvfs.h`.
6. **Mises à jour de sécurité automatiques, activées par défaut** (option A) : `unattended-upgrades`
   (ISO + Recommends du paquet), réglage `52vinx-unattended-upgrades` : dépôt de sécurité Debian
   seulement, jamais sur batterie ni sur connexion limitée, jamais de redémarrage imposé ; instantané
   avant (`80vinx-snapshot`). Activation `21vinx-auto-upgrades` copiée une seule fois par le postinst
   (hors conffiles, le choix de l'utilisateur n'est jamais écrasé) ; interrupteur dans Mises à jour →
   Réglages (`vinx-admin auto-updates on|off`) ; bulle « Système protégé » après une installation, lue
   dans `/var/log/apt/history.log` (lisible sans droits).

## Conséquences

- Aucune dépendance KDE ajoutée ; gvfs/gio (GNOME) remplace KIO pour le réseau, comme prévu par l'ADR 0054.
- Non testé sur matériel : montage réel SMB/SFTP (questions posées par `gio mount` selon le serveur),
  téléphone Android en MTP, exécution nocturne d'unattended-upgrades sur secteur.
- Pas de bulle du bureau au branchement d'un téléphone (il apparaît dans Fichiers) : à ajouter si le
  besoin se confirme.
