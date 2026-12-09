import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Couche des panneaux de la barre : menu système, centre de contrôle, calendrier, confirmation.
// Pilotée par ShellState ; remplit sa fenêtre (couche plein écran transparente en session réelle).
Item {
    id: layer
    anchors.fill: parent

    function sync() {
        const name = ShellState.openPanel
        const all = { system: systemMenu, control: control, calendar: calendar, confirm: confirm, dock: dockMenu, windows: windowMenu, power: powerDialog, search: searchPanel, clipboard: clipboardPanel, emoji: emojiPanel, desktop: desktopMenu, desktopitem: desktopItemMenu, appmenu: appMenu, tray: trayMenu, spaces: spacesPanel, bluetooth: bluetoothDialog, shortcuts: shortcutsPanel, game: gamePanel }
        if (name === "search" || name === "clipboard" || name === "emoji" || name === "shortcuts" || name === "game") ShellState.anchorRect = Qt.rect(layer.width / 2 - 1, layer.height * 0.12, 2, 1)
        if (name === "power" || name === "bluetooth") ShellState.anchorRect = Qt.rect(layer.width / 2 - 1, layer.height * 0.3, 2, 1)
        for (const k in all) {
            const p = all[k]
            if (k === name) { p.anchorRect = ShellState.anchorRect; if (!p.open) p.show() }
            else if (p.open) { p.open = false }
        }
        if (name === "calendar") calendarContent.reset()
        if (name === "search") searchContent.reset()
        if (name === "clipboard") clipboardContent.reset()
        if (name === "emoji") emojiContent.reset()
        if (name === "shortcuts") shortcutsContent.reset()
        if (name === "game") gameContent.reset()
        if (name === "spaces") spacesContent.reset()
    }
    Connections { target: ShellState; function onOpenPanelChanged() { layer.sync() } }
    // Touche Méta (KWin) ou autre programme : org.vinx.Shell.toggleSearch
    Connections { target: ShellService; function onSearchRequested() { if (!ShellState.gaming) ShellState.toggle("search", Qt.rect(0, 0, 0, 0)) } }
    // Raccourcis globaux (vinx-shellctl) : panneaux ancrés comme depuis la barre.
    Connections {
        target: ShellService
        function onPanelRequested(name) {
            const w = layer.width, h = Theme.topbarHeight
            const rects = { control: Qt.rect(w - 48, 0, 32, h), calendar: Qt.rect(w / 2 - 60, 0, 120, h),
                            system: Qt.rect(8, 0, 32, h), spaces: Qt.rect(w - 260, 0, 60, h), search: Qt.rect(0, 0, 0, 0), clipboard: Qt.rect(0, 0, 0, 0), emoji: Qt.rect(0, 0, 0, 0), shortcuts: Qt.rect(0, 0, 0, 0), game: Qt.rect(0, 0, 0, 0) }
            if (rects[name] !== undefined) ShellState.toggle(name, rects[name])
        }
    }
    // Demandes d'extinction venant de KDE (bouton d'alimentation, applications) : boîte VinX.
    Connections {
        target: DesktopPrompts
        function onLogoutRequested(action) { ShellState.askPower(action) }
    }
    // Capture d'écran VinX : l'image reste dans le presse-papiers après la fermeture de l'outil.
    Connections { target: ShellService; function onImageCopyRequested(path) { Clipboard.copyImageFile(path) } }
    Connections { target: ShellService; function onPinRequested(id) { if (Tasks.backend) Tasks.backend.pinApp(id) } }
    // Réglage modifié par Paramètres (fond d'écran, dock…) : relecture immédiate.
    Connections { target: ShellService; function onPreferencesReloadRequested() { Preferences.reload() } }
    // Sens du défilement (ADR 0068) : pavé tactile « naturel » par défaut (comme un téléphone),
    // souris inchangée ; réappliqué à chaque branchement et quand Paramètres change le réglage.
    function applyScroll() {
        Pointer.apply(String(Preferences.value("input/naturalScroll", true)) !== "false",
                      String(Preferences.value("input/naturalScrollMouse", false)) === "true")
    }
    Connections { target: Pointer; function onDevicesChanged() { layer.applyScroll() } }
    Connections { target: Preferences; function onChanged() { layer.applyScroll() } }
    Timer { running: Session.environment("VINX_SESSION") === "1"; interval: 1500; onTriggered: layer.applyScroll() }
    // L'historique doit suivre le presse-papiers dès le démarrage, pas seulement à l'ouverture de Méta+V.
    Component.onCompleted: { sync(); Clipboard.items }

    Menu {
        id: systemMenu
        onClosed: if (ShellState.openPanel === "system") ShellState.close()
        model: [
            { text: qsTr("À propos de cet ordinateur"), iconName: "info" },
            { separator: true },
            { text: qsTr("Paramètres…"), iconName: "sliders" },
            { text: qsTr("Store…"), iconName: "bag" },
            { separator: true },
            { text: qsTr("Verrouiller l'écran"), iconName: "lock" },
            { text: qsTr("Mettre en veille"), iconName: "moon" },
            { text: qsTr("Fermer la session…"), iconName: "logout" },
            { text: qsTr("Redémarrer…"), iconName: "restart" },
            { text: qsTr("Éteindre…"), iconName: "power" }
        ]
        onTriggered: (i) => {
            ShellState.close()
            switch (i) {
            case 0: Session.launch("vinx-settings", ["--page", "about"]); break
            case 2: Session.launch("vinx-settings"); break
            case 3: Session.launch("vinx-store"); break
            case 5: Session.lock(); break
            case 6: Session.suspend(); break
            case 7: ShellState.askPower("logout"); break
            case 8: ShellState.askPower("reboot"); break
            case 9: ShellState.askPower("poweroff"); break
            }
        }
    }

    // Fenêtres d'une application du dock (clic quand elle en a plusieurs) : les réduites sont marquées.
    Menu {
        id: windowMenu
        objectName: "windowMenu"
        edge: Popover.Above
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "windows") ShellState.close()
        readonly property var info: ShellState.windowList
        readonly property var wins: Tasks.backend && Tasks.backend.windows && info.index !== undefined
                                    ? (Tasks.backend.revision, Tasks.backend.windows(info.index)) : []
        model: {
            const m = [{ header: info.name || "" }]
            for (const w of wins)
                m.push({ text: w.title, iconName: w.active && !w.minimized ? "check" : "",
                         shortcut: w.minimized ? qsTr("Réduite") : "" })
            m.push({ separator: true }, { text: qsTr("Toutes les fenêtres"), iconName: "grid", shortcut: "Méta+W" })
            return m
        }
        onTriggered: (i, entry) => {
            const idx = info.index
            ShellState.close()
            if (i >= 1 && i <= wins.length) Tasks.backend.activateWindow(idx, i - 1)
            else Session.invokeKWinShortcut("Overview")
        }
    }

    // Menu contextuel d'une icône du dock (au-dessus de l'icône).
    Menu {
        id: dockMenu
        edge: Popover.Above
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "dock") ShellState.close()
        readonly property var info: ShellState.dockMenu
        model: {
            const m = [{ header: info.name || "" }, { text: qsTr("Nouvelle fenêtre") }]
            m.push({ text: info.pinned ? qsTr("Retirer du dock") : qsTr("Garder dans le dock") })
            if (info.running) m.push({ separator: true }, { text: qsTr("Quitter") })
            return m
        }
        onTriggered: (i, entry) => {
            const idx = info.index
            ShellState.close()
            if (entry.text === qsTr("Nouvelle fenêtre")) Tasks.backend.newInstance(idx)
            else if (entry.text === qsTr("Quitter")) Tasks.backend.close(idx)
            else Tasks.backend.togglePin(idx)
        }
    }

    // Demande d'association Bluetooth de l'agent VinX (ADR 0062) : ouverte à l'arrivée, fermée quand
    // BlueZ abandonne ou que l'appareil est associé.
    BluetoothPairDialog {
        id: bluetoothDialog
        onClosed: if (ShellState.openPanel === "bluetooth") ShellState.close()
    }
    Connections {
        target: Bluetooth
        function onRequestChanged() {
            if (Bluetooth.request.type) ShellState.askBluetooth()
            else if (ShellState.openPanel === "bluetooth") ShellState.close()
        }
    }

    PowerDialog {
        id: powerDialog
        action: ShellState.powerAction
        onClosed: if (ShellState.openPanel === "power") ShellState.close()
    }

    // Menu contextuel du bureau : widgets, fond d'écran.
    Menu {
        id: desktopMenu
        onClosed: if (ShellState.openPanel === "desktop") ShellState.close()
        readonly property int rev: Preferences.revision
        function on(k, def) { rev; const v = Preferences.value("widgets/" + k, def); return v === true || v === "true" }
        // Créé sur le Bureau, puis ouvert (document) ou montré dans Fichiers (dossier).
        function create(name, folder) {
            const path = Session.createInDesktop(name, folder)
            if (path !== "") Session.launch(folder ? "vinx-files" : "xdg-open", [path])
        }
        model: [
            { header: qsTr("Nouveau") },
            { text: qsTr("Dossier"), iconName: "folder", act: "mkdir" },
            { text: qsTr("Document texte"), iconName: "doc", act: "new", file: qsTr("Nouveau document") + ".txt" },
            { text: qsTr("Document Writer"), iconName: "doc", act: "new", file: qsTr("Nouveau document") + ".odt" },
            { text: qsTr("Classeur Calc"), iconName: "table", act: "new", file: qsTr("Nouveau classeur") + ".ods" },
            { text: qsTr("Présentation Impress"), iconName: "image", act: "new", file: qsTr("Nouvelle présentation") + ".odp" },
            { separator: true },
            { text: qsTr("Ouvrir le Terminal ici"), iconName: "terminal", act: "terminal" },
            { separator: true },
            { header: qsTr("Widgets") },
            { text: qsTr("Horloge"), checked: on("clock", true), act: "w", key: "clock", def: true },
            { text: qsTr("Calendrier"), checked: on("calendar", false), act: "w", key: "calendar", def: false },
            { text: qsTr("Note rapide"), checked: on("note", false), act: "w", key: "note", def: false },
            { separator: true },
            { text: qsTr("Changer le fond d'écran…"), iconName: "image", act: "wallpaper" },
            { text: qsTr("Paramètres…"), iconName: "sliders", act: "settings" }
        ]
        onTriggered: (i, e) => {
            ShellState.close()
            switch (e.act) {
            case "mkdir": create(qsTr("Nouveau dossier"), true); break
            case "new": create(e.file, false); break
            case "terminal": Session.launch("vinx-terminal", ["--workdir", Session.desktopPath()]); break
            case "w": Preferences.setValue("widgets/" + e.key, !on(e.key, e.def)); break
            case "wallpaper": Session.launch("vinx-settings", ["--page", "wallpaper"]); break
            case "settings": Session.launch("vinx-settings"); break
            }
        }
    }

    // Clic droit sur une icône du bureau (ADR 0067) : ouvrir, extraire, compresser, corbeille.
    Menu {
        id: desktopItemMenu
        onClosed: if (ShellState.openPanel === "desktopitem") ShellState.close()
        readonly property var item: ShellState.desktopItem || ({})
        readonly property bool archive: /\.(zip|tar|tgz|7z|rar|tar\.(gz|xz|bz2|zst))$/i.test(String(item.name || ""))
        model: [
            { text: qsTr("Ouvrir"), iconName: "folder", act: "open" },
            { text: qsTr("Afficher dans Fichiers"), iconName: "folder", act: "show" }
        ].concat(archive ? [{ separator: true }, { text: qsTr("Extraire ici"), iconName: "archive", act: "extract" }]
                         : [{ separator: true }, { text: qsTr("Compresser en .zip"), iconName: "archive", act: "zip" }])
         // Outils du quotidien (ADR 0067), exécutés par Fichiers sur l'élément.
         .concat(item.isDir ? [] : [
             /\.(docx?|odt|rtf|txt|xlsx?|ods|csv|pptx?|odp|odg|jpe?g|png|webp|bmp|gif|tiff?)$/i.test(String(item.name || "")) ? { text: qsTr("Convertir en PDF"), iconName: "doc", act: "pdf" } : null,
             image ? { text: qsTr("Réduire ou convertir…"), iconName: "image", act: "reduce" } : null,
             { text: qsTr("Envoyer par e-mail"), iconName: "mail", act: "mail" }].filter(x => x))
         .concat([{ separator: true }, { text: qsTr("Mettre à la corbeille"), iconName: "trash", act: "trash" }])
        readonly property bool image: /\.(jpe?g|png|webp|bmp|gif|tiff?)$/i.test(String(item.name || ""))
        onTriggered: (i, e) => {
            ShellState.close()
            const it = desktopItemMenu.item
            switch (e.act) {
            case "open": Session.launch("xdg-open", [it.path]); break
            case "show": Session.launch("vinx-files", [it.isDir ? it.path : Session.desktopPath()]); break
            // Fichiers extrait une archive passée en argument, à côté d'elle, puis montre le dossier.
            case "extract": Session.launch("vinx-files", [it.path]); break
            case "pdf": case "reduce": case "mail": Session.launch("vinx-files", ["--tool", e.act, it.path]); break
            case "zip": Session.launch("bsdtar", ["-a", "-cf", Session.desktopPath() + "/" + it.name.replace(/\.[^./]*$/, "") + ".zip", "-C", Session.desktopPath(), it.name]); break
            case "trash": Session.launch("gio", ["trash", it.path]); break
            }
        }
    }

    // Menu global de l'application active ; les sous-menus se rouvrent à la place.
    Menu {
        id: appMenu
        property var entries: []
        onClosed: if (ShellState.openPanel === "appmenu") ShellState.close()
        function load(action) {
            entries = MenuBridge.items(action)
            // DBusMenu est asynchrone : relecture une fois le menu mis à jour.
            reload.action = action; reload.restart()
        }
        Timer { id: reload; property var action; interval: 150; onTriggered: appMenu.entries = MenuBridge.items(action) }
        Connections { target: ShellState; function onAppMenuActionChanged() { if (ShellState.appMenuAction) appMenu.load(ShellState.appMenuAction) } }
        model: entries.map(e => e.separator ? { separator: true }
                                            : { text: e.text + (e.submenu ? "  ›" : ""), enabled: e.enabled,
                                                checked: e.checkable ? e.checked : undefined, shortcut: e.shortcut })
        onTriggered: (i) => {
            const e = entries[i]
            if (!e) return
            if (e.submenu) { ShellState.openAppMenu(ShellState.anchorRect, e.action, ShellState.screenName); return }
            ShellState.close()
            MenuBridge.trigger(e.action)
        }
    }

    // Menu d'une icône de la zone de notification (ADR 0057).
    Menu {
        id: trayMenu
        property var entries: []
        onClosed: if (ShellState.openPanel === "tray") ShellState.close()
        Connections {
            target: ShellState
            function onOpenPanelChanged() { if (ShellState.openPanel === "tray") trayMenu.entries = Tray.menu(ShellState.trayKey) }
        }
        model: entries.map(e => e.separator ? { separator: true } : { text: e.text, enabled: e.enabled, checked: e.checkable ? e.checked : undefined })
        onTriggered: (i) => {
            const e = entries[i]
            ShellState.close()
            if (e) Tray.triggerMenu(ShellState.trayKey, e.id)
        }
    }

    // Recherche globale, centrée en haut de l'écran.
    Popover {
        id: searchPanel
        padding: Theme.space3
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "search") ShellState.close()
        Search { id: searchContent; onDone: ShellState.close() }
    }

    // Historique du presse-papiers (Méta+V), centré comme la recherche.
    Popover {
        id: clipboardPanel
        padding: Theme.space3
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "clipboard") ShellState.close()
        ClipboardPanel { id: clipboardContent; onDone: ShellState.close() }
    }

    // Sélecteur d'emoji (Méta+., ADR 0060), centré comme la recherche.
    Popover {
        id: emojiPanel
        padding: Theme.space3
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "emoji") ShellState.close()
        EmojiPanel { id: emojiContent; onDone: ShellState.close() }
    }

    // Aide-mémoire des raccourcis (Méta+F1, ADR 0072), centré comme la recherche.
    Popover {
        id: shortcutsPanel
        padding: Theme.space4
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "shortcuts") ShellState.close()
        ShortcutsPanel { id: shortcutsContent; onDone: ShellState.close() }
    }

    // Superposition de jeu (Méta+G, ADR 0073), centrée comme la recherche.
    Popover {
        id: gamePanel
        padding: Theme.space4
        align: Popover.Center
        onClosed: if (ShellState.openPanel === "game") ShellState.close()
        GamePanel { id: gameContent; onDone: ShellState.close() }
    }

    // Espaces de travail (ADR 0044), sous les points de la barre.
    Popover {
        id: spacesPanel
        padding: Theme.space2
        align: Popover.End
        onClosed: if (ShellState.openPanel === "spaces") ShellState.close()
        SpacesPanel { id: spacesContent; onDone: ShellState.close() }
    }

    Popover {
        id: control
        padding: Theme.space3
        align: Popover.End
        unfold: true
        onClosed: if (ShellState.openPanel === "control") ShellState.close()
        onOpenChanged: if (open) controlContent.play(anchorCenterX - padding)
        ControlCenter { id: controlContent }
    }

    Popover {
        id: calendar
        padding: Theme.space3
        align: Popover.End
        onClosed: if (ShellState.openPanel === "calendar") ShellState.close()
        CalendarPanel { id: calendarContent }
    }

    // Confirmation des actions irréversibles (éteindre, redémarrer, fermer la session).
    Popover {
        id: confirm
        padding: Theme.space4
        align: Popover.End
        onClosed: if (ShellState.openPanel === "confirm") ShellState.close()
        readonly property var texts: ({
            poweroff: [qsTr("Éteindre l'ordinateur ?"), qsTr("Éteindre")],
            reboot: [qsTr("Redémarrer l'ordinateur ?"), qsTr("Redémarrer")],
            logout: [qsTr("Fermer la session ?"), qsTr("Fermer la session")]
        })
        readonly property var current: texts[ShellState.pendingAction] || ["", ""]
        Column {
            spacing: Theme.space4
            width: 280
            Column {
                spacing: Theme.space1
                Label { text: confirm.current[0]; font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold }
                Label { text: qsTr("Les documents non enregistrés seront perdus."); level: Label.Secondary; width: 280; wrapMode: Text.WordWrap }
            }
            Row {
                anchors.right: parent.right
                spacing: Theme.space2
                Button { text: qsTr("Annuler"); onClicked: ShellState.close() }
                Button {
                    text: confirm.current[1]
                    variant: Button.Primary
                    onClicked: {
                        const a = ShellState.pendingAction
                        ShellState.close()
                        if (a === "poweroff") Session.powerOff()
                        else if (a === "reboot") Session.reboot()
                        else if (a === "logout") Session.logout()
                    }
                }
            }
        }
    }
}
