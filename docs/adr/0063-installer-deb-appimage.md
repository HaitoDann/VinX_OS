# ADR 0063 — Installer : paquets .deb, AppImage et .flatpakref téléchargés

- **Statut** : accepté (maquette A choisie par l'utilisateur le 02/12/2026) — à vérifier sur le portable
- **Date** : 2026-12-02

## Contexte

Depuis le retrait de Discover (ADR 0025), rien n'ouvrait un `.deb`, une `.AppImage` ou un `.flatpakref`
téléchargé : un double-clic dans Fichiers n'aboutissait pas. L'utilisateur veut une installation
« ergonomique et visuelle ». Trois présentations ont été maquettées (petite fenêtre dédiée, fiche dans le
Store, bulle dans Téléchargements) ; **A, la petite fenêtre dédiée**, est retenue.

## Décision

- Nouvelle application **`vinx-installer`** (`shell/apps/installer`, « Installer »), associée par défaut aux
  types `application/vnd.debian.binary-package`, `application/x-deb`, `application/vnd.appimage`,
  `application/x-iso9660-appimage` et `application/vnd.flatpak.ref` (`session/xdg/*mimeapps.list`).
  Elle n'apparaît pas dans le lanceur (`NoDisplay`).
- Service **`LocalApps`** (Vinx.System, `localapps.cpp`), analyses sans effet de bord dans `pkgfile.h` :

  | Fichier | Lecture | Installation |
  |---|---|---|
  | `.deb` | `dpkg-deb -f` (champs), `dpkg-deb -c` + extraction du lanceur et de l'icône, `dpkg-query` (version installée), `dpkg --print-architecture`, `apt-get -s install` (composants ajoutés, dépendances introuvables) | `pkcon install-local` : polkit demande le mot de passe administrateur (agent VinX) |
  | AppImage | **sans l'exécuter** : fin de la partie ELF calculée, puis `unsquashfs -o <décalage> -lls / -cat` pour le `.desktop` et l'icône ; repli sur le nom du fichier | rangée dans `~/Applications` (déplacée depuis le dossier personnel, copiée depuis une clé), rendue exécutable, lanceur `~/.local/share/applications/vinx-appimage-<nom>.desktop` (`X-VinX-AppImage`), icône dans `~/.local/share/vinx/appimages` ; sans mot de passe |
  | `.flatpakref` | champs `[Flatpak Ref]`, `flatpak info --user` | `flatpak install --user --from`, comme le Store |

- **Sécurité** : bandeau orange pour tout `.deb` ou AppImage (« ne vient pas du Store… »). Si une application de
  même nom existe sur Flathub (`flatpak search`), un encadré propose **« Voir dans le Store »** en premier.
  Rouge et bouton désactivé pour un autre processeur ou des composants introuvables. Un `.deb` déjà installé
  propose « Mettre à jour », « Réinstaller » ou « Revenir à cette version ».
- Après l'installation : « Ouvrir », « Garder dans le dock » (nouvelle méthode D-Bus `org.vinx.Shell.pinApp`),
  « Fermer ».
- **Store → Installées → « Depuis un fichier »** : AppImage ajoutées (Supprimer : fichier, lanceur, icône) et
  paquets installés par l'Installer (retenus dans `shell.ini`, `localapps/debs` ; Désinstaller par PackageKit).
- Paquet : recommande `libfuse2t64` (les AppImage ont besoin de FUSE 2) et `squashfs-tools` ; tous deux ajoutés à l'ISO.

## Conséquences

- Un double-clic sur un fichier téléchargé suffit ; l'utilisateur voit ce qu'il installe et d'où ça vient.
- Les AppImage ne se mettent pas à jour seules (annoncé dans la fenêtre et dans le Store).
- Vérifié ici (Debian 13) : examen d'un vrai `.deb` et ajout/suppression d'une vraie AppImage (test
  `package-files`), captures. **Non vérifié** : `pkcon install-local` avec la fenêtre de mot de passe (droits
  administrateur indisponibles pour les tests), ouverture par double-clic dans Fichiers sur le portable.
