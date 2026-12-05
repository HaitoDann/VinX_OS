import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import "AppStyle.js" as AppStyle
import "Calc.js" as Calc

// Recherche globale : calcul, applications, réglages, fichiers, web. Navigation au clavier.
// Lanceur (ADR 0061) : sans saisie, la barre s'étire puis s'ouvre en grille d'applications par catégorie
// (après un court instant, ou tout de suite avec ↓). Taper revient aux résultats.
Column {
    id: search
    width: launcher ? 720 : 600
    Behavior on width { NumberAnimation { duration: Theme.reduceMotion ? 0 : 320; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    spacing: Theme.space2

    property bool launcher: false
    property string category: "all"
    property int gridIndex: 0
    readonly property var categories: [
        { id: "all", label: qsTr("Toutes") },
        { id: "office", label: qsTr("Bureautique"), keys: ["Office", "TextEditor", "Spreadsheet", "WordProcessor", "Presentation"] },
        { id: "internet", label: qsTr("Internet"), keys: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging"] },
        { id: "media", label: qsTr("Multimédia"), keys: ["AudioVideo", "Audio", "Video", "Graphics", "Photography", "Player"] },
        { id: "games", label: qsTr("Jeux"), keys: ["Game"] },
        { id: "tools", label: qsTr("Outils"), keys: ["Utility", "System", "Settings", "Development", "Accessories", "FileManager"] }
    ]
    function categoryOf(a) {
        const c = a.categories || []
        for (const cat of categories.slice(1))
            if (cat.id !== "tools" && cat.keys.some(k => c.indexOf(k) >= 0)) return cat.id
        return "tools"
    }
    readonly property var gridApps: {
        const list = apps.slice().sort((x, y) => x.name.localeCompare(y.name))
        return category === "all" ? list : list.filter(a => categoryOf(a) === category)
    }
    function openLauncher() { if (field.text === "") { launcher = true; gridIndex = 0 } }
    Timer { id: launcherDelay; interval: 380; onTriggered: search.openLauncher() }

    property var apps: []
    // Reprendre où j'en étais (ADR 0072) : documents, dossiers et applications récents.
    property var recentDocs: []
    property var recentDirs: []
    property var recentApps: []
    function loadRecents() {
        recentDocs = FileSearch.recentFiles(4)
        recentDirs = FileSearch.recentFolders(4)
        const ids = String(Preferences.value("search/recentApps", "")).split(",").filter(x => x !== "")
        recentApps = ids.map(id => apps.find(a => a.id === id)).filter(a => !!a).slice(0, 6)
    }
    function rememberApp(id) {
        const ids = [id].concat(String(Preferences.value("search/recentApps", "")).split(",").filter(x => x !== "" && x !== id)).slice(0, 8)
        Preferences.setValue("search/recentApps", ids.join(","))
    }
    function ago(ms) {
        const m = Math.max(0, Math.round((Date.now() - ms) / 60000))
        if (m < 1) return qsTr("à l'instant")
        if (m < 60) return qsTr("il y a %1 min").arg(m)
        if (m < 24 * 60) return qsTr("il y a %1 h").arg(Math.floor(m / 60))
        if (m < 48 * 60) return qsTr("hier")
        return new Date(ms).toLocaleDateString(Qt.locale(), "d MMM")
    }
    property var items: []          // résultats aplatis : { kind, title, subtitle, glyph, appId, run }
    property int selected: 0
    signal done()

    function reset() {
        launcher = false
        category = "all"
        field.text = ""
        apps = Applications.all()
        loadRecents()
        refresh()
        field.forceActiveFocus()
        launcherDelay.restart()
    }

    function fold(s) { return String(s).normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase() }

    function actions() {
        return [
            { title: Theme.dark ? qsTr("Passer en apparence claire") : qsTr("Passer en apparence sombre"), glyph: Theme.dark ? "sun" : "moon",
              keys: "theme apparence sombre clair mode", run: () => Preferences.setValue("appearance/dark", !Theme.dark) },
            { title: Notifications.doNotDisturb ? qsTr("Désactiver Ne pas déranger") : qsTr("Activer Ne pas déranger"), glyph: "bell-off",
              keys: "ne pas deranger notifications concentration", run: () => Preferences.setValue("notifications/dnd", !Notifications.doNotDisturb) },
            { title: Network.wirelessEnabled ? qsTr("Désactiver le Wi-Fi") : qsTr("Activer le Wi-Fi"), glyph: "wifi",
              keys: "wifi reseau internet sans fil", available: Network.available, run: () => Network.wirelessEnabled = !Network.wirelessEnabled },
            { title: Bluetooth.powered ? qsTr("Désactiver le Bluetooth") : qsTr("Activer le Bluetooth"), glyph: "bluetooth",
              keys: "bluetooth", available: Bluetooth.available, run: () => Bluetooth.powered = !Bluetooth.powered },
            { title: qsTr("Vue d'ensemble des fenêtres"), glyph: "grid", keys: "vue ensemble expose fenetres bureaux espaces",
              run: () => Session.invokeKWinShortcut("Overview") },
            { title: qsTr("Fond d'écran"), glyph: "image", keys: "fond ecran wallpaper apparence", run: () => Session.launch("vinx-settings", ["--page", "wallpaper"]) },
            { title: qsTr("Paramètres"), glyph: "sliders", keys: "parametres reglages preferences", run: () => Session.launch("vinx-settings") },
            { title: qsTr("Store"), glyph: "bag", keys: "store applications installer logiciels packs", run: () => Session.launch("vinx-store") },
            { title: qsTr("Verrouiller l'écran"), glyph: "lock", keys: "verrouiller ecran session", run: () => Session.lock() },
            { title: qsTr("Afficher le mot de passe du Wi-Fi"), glyph: "wifi", keys: "wifi mot de passe cle partager reseau", available: Network.available,
              run: () => Session.launch("vinx-settings", ["--page", "network"]) },
            { title: qsTr("Se concentrer 25 minutes"), glyph: "bell-off", keys: "concentration focus pomodoro travail ne pas deranger",
              run: () => ShellState.startFocus("25") },
            { title: qsTr("Raccourcis clavier"), glyph: "keyboard", keys: "raccourcis clavier aide touches aide-memoire",
              run: () => ShellState.toggle("shortcuts", Qt.rect(0, 0, 0, 0)) },
            { title: qsTr("Capture d'écran"), glyph: "image", keys: "capture ecran screenshot impr video enregistrer", run: () => Session.launch("vinx-screenshot") }
        ]
    }

    // Pages de Paramètres ouvertes directement (« paramètre wifi » → Réseau).
    readonly property var settingsPages: [
        { page: "network", title: qsTr("Réseau et Wi-Fi"), keys: "wifi wi-fi reseau internet ethernet vpn proxy mot de passe" },
        { page: "bluetooth", title: qsTr("Bluetooth"), keys: "bluetooth casque souris clavier sans fil appairer" },
        { page: "displays", title: qsTr("Écrans"), keys: "ecran ecrans moniteur resolution projecteur echelle luminosite" },
        { page: "sound", title: qsTr("Son"), keys: "son audio volume micro haut-parleur casque" },
        { page: "power", title: qsTr("Énergie"), keys: "energie batterie veille alimentation performances profil" },
        { page: "printers", title: qsTr("Imprimantes"), keys: "imprimante imprimer scanner" },
        { page: "notifications", title: qsTr("Notifications et concentration"), keys: "notifications bulles ne pas deranger concentration" },
        { page: "keyboard", title: qsTr("Clavier et raccourcis"), keys: "clavier raccourcis touches disposition azerty" },
        { page: "appearance", title: qsTr("Apparence"), keys: "apparence theme sombre clair couleur accent police" },
        { page: "wallpaper", title: qsTr("Fond d'écran"), keys: "fond ecran wallpaper image" },
        { page: "dock", title: qsTr("Dock"), keys: "dock barre applications epinglees" },
        { page: "accessibility", title: qsTr("Accessibilité"), keys: "accessibilite texte taille animations contraste" },
        { page: "users", title: qsTr("Utilisateurs"), keys: "utilisateurs compte mot de passe session" },
        { page: "storage", title: qsTr("Stockage"), keys: "stockage disque espace nettoyer" },
        { page: "updates", title: qsTr("Mises à jour"), keys: "mises a jour mise a jour logiciels paquets" },
        { page: "datetime", title: qsTr("Date et heure"), keys: "date heure fuseau horloge" },
        { page: "defaultapps", title: qsTr("Applications par défaut"), keys: "applications par defaut navigateur courriel ouvrir avec" },
        { page: "backup", title: qsTr("Sauvegarde"), keys: "sauvegarde instantanes restaurer" },
        { page: "games", title: qsTr("Jeux et manettes"), keys: "jeux jeu manette gamepad steam performances" },
        { page: "about", title: qsTr("À propos"), keys: "a propos version systeme ordinateur" }
    ]
    // Groupe suivant (Tab) : premier résultat d'un autre groupe.
    function nextGroup() {
        const k = items[selected] ? items[selected].kind : ""
        for (let i = 1; i <= items.length; ++i) {
            const j = (selected + i) % items.length
            if (items[j].kind !== k) { selected = j; return }
        }
    }
    function refresh() {
        const q = fold(field.text.trim())
        const out = []
        const raw = field.text.trim()
        // Préfixes : « > » commande, « ? » aide (raccourcis et réglages). Le calcul est reconnu seul.
        if (raw.startsWith(">")) {
            const cmd = raw.slice(1).trim()
            if (cmd !== "")
                out.push({ kind: qsTr("Commande"), title: qsTr("Exécuter « %1 »").arg(cmd), subtitle: qsTr("Lancée sans terminal ; Entrée pour valider"), glyph: "terminal",
                           run: () => Session.launch("sh", ["-c", cmd]) })
            out.push({ kind: qsTr("Commande"), title: qsTr("Ouvrir dans le Terminal"), glyph: "terminal",
                       run: () => Session.launch("vinx-terminal", cmd !== "" ? ["-e", cmd] : []) })
        } else if (raw.startsWith("?")) {
            const h = fold(raw.slice(1).trim())
            for (const sc of Shortcuts.list())
                if (sc.keys && (h === "" || fold(sc.label + " " + sc.section).includes(h)))
                    out.push({ kind: qsTr("Raccourcis"), title: sc.label, subtitle: String(sc.keys).split("\t")[0].replace(/Meta/g, qsTr("Méta")), glyph: "keyboard",
                               run: () => ShellState.toggle("shortcuts", Qt.rect(0, 0, 0, 0)) })
            for (const pg of settingsPages)
                if (h !== "" && (fold(pg.title).includes(h) || pg.keys.includes(h)))
                    out.push({ kind: qsTr("Paramètres"), title: pg.title, glyph: "sliders", run: () => Session.launch("vinx-settings", ["--page", pg.page]) })
        } else if (q !== "") {
            const v = Calc.evaluate(field.text)
            if (v !== null)
                out.push({ kind: qsTr("Calcul"), title: "= " + Calc.format(v), subtitle: qsTr("Entrée pour copier le résultat"), glyph: "equals",
                           run: () => { clipboard.text = String(v); clipboard.selectAll(); clipboard.copy() } })
            const ranked = []
            for (const a of apps) {
                const n = fold(a.name)
                const score = n.startsWith(q) ? 3 : n.includes(q) ? 2 : fold(a.genericName + " " + a.keywords + " " + a.id).includes(q) ? 1 : 0
                if (score) ranked.push({ a: a, score: score })
            }
            ranked.sort((x, y) => y.score - x.score)
            // « paramètre wifi » : le mot « paramètre » est ignoré pour chercher la page.
            const sq = q.replace(/^(parametres?|reglages?|options?)\s+/, "")
            const pages = settingsPages.filter(pg => fold(pg.title).includes(sq) || pg.keys.includes(sq)).slice(0, 3)
            const acts = actions().filter(act => act.available !== false && (fold(act.title).includes(q) || act.keys.includes(sq)))
            // Meilleur résultat : application dont le nom commence par la saisie, sinon page de réglages.
            const best = ranked.length && ranked[0].score === 3 ? "app" : pages.length && sq !== q ? "page" : ranked.length ? "app" : pages.length ? "page" : ""
            if (best === "app") {
                const a = ranked.shift().a
                out.push({ kind: qsTr("Meilleur résultat"), title: a.name, subtitle: a.genericName, appId: a.id, run: () => { search.rememberApp(a.id); Applications.launch(a.id) } })
            } else if (best === "page") {
                const pg = pages.shift()
                out.push({ kind: qsTr("Meilleur résultat"), title: pg.title, subtitle: qsTr("Paramètres"), glyph: "sliders", run: () => Session.launch("vinx-settings", ["--page", pg.page]) })
            }
            for (const act of acts)
                out.push({ kind: qsTr("Actions"), title: act.title, glyph: act.glyph, run: act.run })
            for (const pg of pages)
                out.push({ kind: qsTr("Paramètres"), title: pg.title, glyph: "sliders", run: () => Session.launch("vinx-settings", ["--page", pg.page]) })
            for (const f of FileSearch.search(field.text, 6))
                out.push({ kind: qsTr("Fichiers"), title: f.name, subtitle: f.folder, glyph: "doc", run: () => FileSearch.open(f.path) })
            for (const r of ranked.slice(0, 5))
                out.push({ kind: qsTr("Applications"), title: r.a.name, subtitle: r.a.genericName, appId: r.a.id, run: () => { search.rememberApp(r.a.id); Applications.launch(r.a.id) } })
            out.push({ kind: qsTr("Web"), title: qsTr("Rechercher « %1 » sur le web").arg(field.text.trim()), glyph: "globe",
                       run: () => FileSearch.openUrl("https://duckduckgo.com/?q=" + encodeURIComponent(field.text.trim())) })
        }
        items = out
        selected = 0
    }

    function launchGrid(i) {
        const a = gridApps[i]
        if (!a) return
        done()
        rememberApp(a.id)
        Applications.launch(a.id)
    }

    function run(i) {
        const it = items[i]
        if (!it) return
        done()
        it.run()
    }

    TextEdit { id: clipboard; visible: false }

    // ---------- Champ ----------
    Rectangle {
        width: parent.width; height: 48
        radius: Theme.radiusMd
        color: Theme.surfaceHover
        Icon { id: lens; name: "search"; width: 20; height: 20; color: Theme.textSecondary; anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter } }
        TextInput {
            id: field
            objectName: "searchField"
            anchors { left: lens.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fsXl
            color: Theme.text
            selectionColor: Theme.accent
            clip: true
            onTextChanged: { search.launcher = false; search.refresh(); if (text === "") launcherDelay.restart(); else launcherDelay.stop() }
            // En mode lanceur, les flèches parcourent la grille ; Tab change de catégorie.
            Keys.onDownPressed: {
                if (search.launcher) search.gridIndex = Math.min(search.gridApps.length - 1, search.gridIndex + grid.columns)
                else if (text === "") search.openLauncher()
                else search.selected = Math.min(search.items.length - 1, search.selected + 1)
            }
            Keys.onUpPressed: {
                if (search.launcher) search.gridIndex = Math.max(0, search.gridIndex - grid.columns)
                else search.selected = Math.max(0, search.selected - 1)
            }
            Keys.onLeftPressed: (e) => { if (search.launcher) search.gridIndex = Math.max(0, search.gridIndex - 1); else e.accepted = false }
            Keys.onRightPressed: (e) => { if (search.launcher) search.gridIndex = Math.min(search.gridApps.length - 1, search.gridIndex + 1); else e.accepted = false }
            Keys.onTabPressed: {
                if (!search.launcher) { search.nextGroup(); return }
                const i = search.categories.findIndex(c => c.id === search.category)
                search.category = search.categories[(i + 1) % search.categories.length].id
                search.gridIndex = 0
            }
            Keys.onReturnPressed: search.launcher ? search.launchGrid(search.gridIndex) : search.run(search.selected)
            Keys.onEnterPressed: search.launcher ? search.launchGrid(search.gridIndex) : search.run(search.selected)
            Keys.onEscapePressed: search.done()
            Label {
                visible: field.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Rechercher…  (> commande, ? aide)")
                level: Label.Tertiary
                font.pixelSize: Theme.fsXl
            }
        }
    }

    // ---------- Reprendre où j'en étais (ADR 0072) ----------
    Column {
        id: recents
        objectName: "recents"
        visible: field.text === "" && (search.recentDocs.length > 0 || search.recentDirs.length > 0 || search.recentApps.length > 0)
        width: parent.width
        spacing: Theme.space2
        Label { text: qsTr("Reprendre"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm; level: Label.Secondary; leftPadding: Theme.space1 }
        // Documents récents : type et heure.
        Grid {
            visible: search.recentDocs.length > 0
            columns: 2; columnSpacing: Theme.space2; rowSpacing: Theme.space2
            Repeater {
                model: search.recentDocs
                Rectangle {
                    id: docCard
                    required property var modelData
                    width: (recents.width - Theme.space2) / 2; height: 52
                    radius: Theme.radiusMd
                    color: docMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                    FileTypeIcon { id: docIcon; x: 10; anchors.verticalCenter: parent.verticalCenter; size: 32; width: 32; height: 32; fileName: docCard.modelData.name }
                    Column {
                        anchors { left: docIcon.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: docCard.modelData.name; elide: Text.ElideMiddle; font.weight: Font.Medium }
                        Label { width: parent.width; text: search.ago(docCard.modelData.time) + " · " + docCard.modelData.folder; elide: Text.ElideRight
                                level: Label.Secondary; font.pixelSize: Theme.fsXs }
                    }
                    MouseArea { id: docMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { search.done(); FileSearch.open(docCard.modelData.path) } }
                }
            }
        }
        // Dossiers récents (couleurs des dossiers) et applications récentes.
        Row {
            spacing: Theme.space2
            Repeater {
                model: search.recentDirs
                Rectangle {
                    id: dirChip
                    required property var modelData
                    height: 32; width: dirRow.implicitWidth + 20; radius: 16
                    color: dirMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                    Row {
                        id: dirRow
                        anchors.centerIn: parent
                        spacing: 6
                        FileTypeIcon { size: 20; width: 20; height: 20; isDir: true; fileName: dirChip.modelData.name; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: dirChip.modelData.name; font.pixelSize: Theme.fsSm; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: dirMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { search.done(); FileSearch.open(dirChip.modelData.path) } }
                }
            }
            Item { width: Theme.space2; height: 1; visible: search.recentDirs.length > 0 && search.recentApps.length > 0 }
            Repeater {
                model: search.recentApps
                Item {
                    id: appChip
                    required property var modelData
                    readonly property var style: AppStyle.forApp(modelData.id)
                    width: 32; height: 32
                    AppIcon { anchors.fill: parent; size: 32; visible: appChip.style !== null; iconName: appChip.style ? appChip.style.glyph : ""; tint: appChip.style ? appChip.style.tint : "#5F6270"; art: appChip.style && appChip.style.art ? appChip.style.art : "" }
                    Image { anchors.fill: parent; visible: appChip.style === null; source: appChip.style === null ? "image://theme/" + (appChip.modelData.icon || appChip.modelData.id) : ""; sourceSize: Qt.size(64, 64) }
                    MouseArea { anchors.fill: parent; onClicked: { search.done(); search.rememberApp(appChip.modelData.id); Applications.launch(appChip.modelData.id) } }
                }
            }
        }
    }

    // ---------- Lanceur : catégories et grille ----------
    Column {
        id: launcherBox
        visible: search.launcher
        width: parent.width
        spacing: Theme.space3
        opacity: search.launcher ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
        Row {
            spacing: Theme.space1
            Repeater {
                model: search.categories
                Rectangle {
                    required property var modelData
                    height: 28; width: catLabel.implicitWidth + Theme.space3 * 2; radius: 14
                    color: search.category === modelData.id ? Theme.accent : catMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                    Label { id: catLabel; anchors.centerIn: parent; text: modelData.label; font.pixelSize: Theme.fsSm
                            font.weight: search.category === modelData.id ? Font.DemiBold : Font.Normal
                            color: search.category === modelData.id ? Theme.accentText : Theme.text }
                    MouseArea { id: catMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { search.category = modelData.id; search.gridIndex = 0; field.forceActiveFocus() } }
                }
            }
        }
        GridView {
            id: grid
            readonly property int columns: 6
            width: parent.width
            cellWidth: width / columns
            // Bibliothèque de jeux (ADR 0073) : jaquettes dans la catégorie Jeux.
            readonly property bool shelf: search.category === "games"
            cellHeight: shelf ? 196 : 96
            height: Math.min(Math.ceil(count / columns), shelf ? 2 : 4) * cellHeight
            Behavior on height { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
            clip: true
            model: search.gridApps
            currentIndex: search.gridIndex
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            delegate: Item {
                id: cell
                required property int index
                required property var modelData
                readonly property var style: AppStyle.forApp(modelData.id)
                width: grid.cellWidth; height: grid.cellHeight
                // Apparition en vague : chaque icône grossit avec un petit décalage.
                scale: search.launcher ? 1 : 0.6
                Behavior on scale { SequentialAnimation { PauseAnimation { duration: Theme.reduceMotion ? 0 : Math.min(cell.index, 18) * 12 }
                                                          NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutBack } } }
                Rectangle {
                    anchors { fill: parent; margins: 3 }
                    radius: Theme.radiusMd
                    color: cell.index === search.gridIndex ? Theme.surfaceActive : cellMouse.containsMouse ? Theme.surfaceHover : "transparent"
                }
                // Jaquette : image du cache Steam, sinon carte sombre avec l'icône du jeu.
                Rectangle {
                    visible: grid.shelf
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
                    width: 100; height: 150; radius: Theme.radiusMd
                    clip: true
                    color: "#1B2A3A"
                    readonly property string coverUrl: grid.shelf ? Gaming.cover(cell.modelData.exec || "") : ""
                    Image { id: coverImg; anchors.fill: parent; source: parent.coverUrl; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(200, 300) }
                    Image {
                        visible: coverImg.status !== Image.Ready
                        anchors.centerIn: parent; width: 48; height: 48
                        source: "image://theme/" + (cell.modelData.icon || cell.modelData.id); sourceSize: Qt.size(96, 96)
                    }
                }
                Label {
                    visible: grid.shelf
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
                    width: grid.cellWidth - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: cell.modelData.name; font.pixelSize: Theme.fsSm
                }
                Column {
                    visible: !grid.shelf
                    anchors.centerIn: parent
                    spacing: Theme.space1
                    Item {
                        width: 44; height: 44
                        anchors.horizontalCenter: parent.horizontalCenter
                        AppIcon { anchors.fill: parent; size: 44; visible: cell.style !== null; iconName: cell.style ? cell.style.glyph : ""; tint: cell.style ? cell.style.tint : "#5F6270"; art: cell.style && cell.style.art ? cell.style.art : "" }
                        Image { id: cellImg; anchors.fill: parent; visible: cell.style === null && status === Image.Ready; source: cell.style === null ? "image://theme/" + (cell.modelData.icon || cell.modelData.id) : ""; sourceSize: Qt.size(88, 88) }
                        // Sans icône : tuile neutre à l'initiale.
                        Rectangle {
                            anchors.fill: parent; radius: 12
                            visible: cell.style === null && cellImg.status !== Image.Ready
                            color: Theme.surfaceActive
                            Label { anchors.centerIn: parent; text: cell.modelData.name.charAt(0).toUpperCase(); font.pixelSize: 20; font.weight: Font.DemiBold; level: Label.Secondary }
                        }
                    }
                    Label { text: cell.modelData.name; width: grid.cellWidth - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; font.pixelSize: Theme.fsSm }
                }
                MouseArea { id: cellMouse; anchors.fill: parent; hoverEnabled: true; onEntered: search.gridIndex = cell.index; onClicked: search.launchGrid(cell.index) }
            }
        }
    }

    Label {
        visible: search.launcher && search.category === "games"
        text: grid.count === 0 ? qsTr("Aucun jeu installé. Trouver des jeux dans le Store →") : qsTr("Trouver d'autres jeux dans le Store →")
        color: Theme.accentForeground; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { search.done(); Session.launch("vinx-store", ["--search", "jeux"]) } }
    }

    // ---------- Résultats ----------
    ListView {
        id: list
        visible: !search.launcher
        width: parent.width
        height: Math.min(contentHeight, 420)
        clip: true
        model: search.items
        currentIndex: search.selected
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Item {
            id: row
            required property int index
            required property var modelData
            readonly property var style: modelData.appId ? AppStyle.forApp(modelData.appId) : null
            // En-tête de section au début de chaque groupe (Applications, Réglages…).
            readonly property bool firstOfKind: index === 0 || search.items[index - 1].kind !== modelData.kind
            width: ListView.view.width
            height: 44 + (firstOfKind ? 26 : 0)
            Label {
                visible: row.firstOfKind
                text: row.modelData.kind
                level: Label.Tertiary
                font.pixelSize: Theme.fsXs
                font.weight: Font.DemiBold
                height: 26
                leftPadding: Theme.space2
                verticalAlignment: Text.AlignBottom
                bottomPadding: 4
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 44
                radius: Theme.radiusMd
                color: row.index === search.selected ? Theme.surfaceActive : mouse.containsMouse ? Theme.surfaceHover : "transparent"
            }
            Row {
                height: 44
                anchors { left: parent.left; leftMargin: Theme.space2; bottom: parent.bottom }
                spacing: Theme.space3
                Item {
                    width: 30; height: 30
                    anchors.verticalCenter: parent.verticalCenter
                    AppIcon { anchors.fill: parent; size: 30; visible: row.style !== null; iconName: row.style ? row.style.glyph : ""; tint: row.style ? row.style.tint : "#5F6270"; art: row.style && row.style.art ? row.style.art : "" }
                    Image {
                        anchors.fill: parent
                        visible: row.style === null && !!row.modelData.appId && status === Image.Ready
                        source: row.style === null && row.modelData.appId ? "image://theme/" + row.modelData.appId : ""
                        sourceSize: Qt.size(60, 60)
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        visible: !row.modelData.appId
                        color: Theme.surfaceActive
                        Icon { anchors.centerIn: parent; name: row.modelData.glyph || "search"; color: Theme.text }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Label { text: row.modelData.title; font.weight: Font.Medium; width: 480 }
                    Label { visible: !!row.modelData.subtitle; text: row.modelData.subtitle || ""; level: Label.Secondary; font.pixelSize: Theme.fsSm; width: 480 }
                }
            }
            MouseArea { id: mouse; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 44; hoverEnabled: true; onClicked: search.run(row.index) }
        }
    }
    Label {
        visible: search.items.length === 0 && field.text !== ""
        width: parent.width; height: 40
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Aucun résultat")
        level: Label.Tertiary
    }
}
