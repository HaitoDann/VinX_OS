# ADR 0062 — Étape 3 sans KDE, brique 3 : agent d'association Bluetooth VinX

- **Statut** : accepté (demandé par l'utilisateur le 02/12/2026) — à vérifier sur le portable
- **Date** : 2026-12-02

## Contexte

Brique 3 de l'ADR 0058. L'association Bluetooth (ADR 0056) passait par l'agent de bluedevil, un module
de `kded6` : ses fenêtres (code à confirmer, code PIN) avaient le style KDE et c'était l'un des
derniers modules kded utiles en session VinX.

## Décision

- **vinx-shell est l'agent BlueZ de la session** : objet `org.bluez.Agent1` publié sur le bus système
  (`/org/vinx/BluetoothAgent`), enregistré avec la capacité `KeyboardDisplay` (associations sécurisées
  par code) puis choisi comme agent par défaut (il répond aussi aux appareils qui demandent eux-mêmes à
  s'associer). Réenregistré quand BlueZ redémarre. Seulement dans le processus vinx-shell
  (`VINX_SHELL_PROCESS=1`) ; Paramètres continue d'appeler `Pair`/`Connect`, les demandes arrivent au bureau.
- **Une fenêtre VinX** au centre de l'écran (`BluetoothPairDialog.qml`, couche des panneaux, qui reçoit
  le clavier), selon la demande de BlueZ :

  | Demande BlueZ | Fenêtre |
  |---|---|
  | `RequestConfirmation` | code à six chiffres, « Associer » / « Refuser » |
  | `DisplayPasskey`, `DisplayPinCode` | code à taper sur le clavier ; les chiffres tapés passent en vert ; fermée quand l'appareil est associé |
  | `RequestPasskey` | champ de saisie du code affiché par l'appareil |
  | `RequestAuthorization` | « Cet appareil demande à s'associer » |
  | `AuthorizeService` | « Autoriser », « Toujours autoriser » (appareil de confiance), « Refuser » ; accepté d'office juste après une association confirmée |
  | `RequestPinCode` (avant Bluetooth 2.1) | sans fenêtre : « 0000 » ; clavier : code aléatoire affiché comme `DisplayPinCode` |
  | `Cancel` | la fenêtre se ferme |

  Fermer la fenêtre revient à refuser (ou à annuler l'association pour un code à taper).
- Module kded **bluedevil désactivé** en session VinX (`VINX_KDED_OFF`, rétabli à la fermeture).
  Le paquet reste installé pour la session de secours Plasma.

## Conséquences

- Plus de fenêtre KDE pendant une association ; un module kded de moins.
- Perdu en session VinX : la **réception de fichiers par Bluetooth** (service OBEX de bluedevil). À
  reprendre plus tard si l'utilisateur en a besoin.
- Non testé sur matériel ici (pas d'adaptateur Bluetooth) : la logique des codes est testée
  (`bluetooth-parsing`), la fenêtre vérifiée en capture (`VINX_BLUETOOTH_DEMO_REQUEST`).
