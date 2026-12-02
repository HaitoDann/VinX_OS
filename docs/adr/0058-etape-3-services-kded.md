# ADR 0058 — Étape 3 sans KDE : services de kded, briques 1 et 2

- **Statut** : accepté — briques 1 à 3 faites (brique 3 : ADR 0062) ; briques suivantes à valider une par une
- **Date** : 2026-12-01

## Contexte

Étape 3 de l'ADR 0051. L'inventaire du portable (25/11/2026) montre les modules de `kded6` actifs :
networkmanagement, bluedevil, statusnotifierwatcher, appmenu, keyboard, audioshortcutsservice, gtkconfig,
smbwatcher, devicenotifications, freespacenotifier, kded_bolt, smart, printmanager, mprisservice,
plasmavault, donationmessage, browserintegration*, remotenotifier, baloosearchmodule, wpad-detector,
ktimezoned, inotify, oom-notifier, kwrited, plasma_accentcolor_service, plasma-session-shortcuts.

## Décision : ordre des briques (une à la fois, testée sur le portable avant la suivante)

1. **Recensement de la zone de notification** (org.kde.StatusNotifierWatcher) : tenu par vinx-shell
   (`traywatcher.h`), à côté de l'hôte (ADR 0057) ; module kded désactivé. ✅
2. **Modules sans utilité pour VinX** désactivés en session VinX (`kded6rc`, `autoload=false`, rétabli à la
   fermeture) : donationmessage, browserintegrationreminder, plasmavault, remotenotifier,
   baloosearchmodule (et gtkconfig, ADR 0052). ✅
3. Agent d'association Bluetooth (bluedevil) → agent VinX, code affiché dans une fenêtre VinX (ADR 0062). ✅
4. Agent de mots de passe réseau (networkmanagement : Wi-Fi, VPN) → agent VinX.
5. Énergie (powerdevil : veille, couvercle, luminosité, batterie faible) → service VinX.
6. Au cas par cas : appmenu (menu global), keyboard, audioshortcutsservice, mprisservice (touches
   multimédia), printmanager, freespacenotifier, smart.

## Conséquences

Chaque brique retire un morceau de KDE sans toucher aux autres ; la session de secours (Plasma) et la
réactivation des modules à la fermeture gardent un retour possible.
