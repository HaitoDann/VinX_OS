import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell
import Vinx.Files

// Fichiers : gestionnaire de fichiers minimal de VinX OS.
// Interface VinX ; copies, corbeille, réseau et conflits délégués à KIO (KDE).
Window {
    // En-tête intégré (ADR 0064) : pas de barre de titre KWin ; pastilles et déplacement dans la fenêtre.
    // Paramètres → Apparence permet de revenir à la barre de titre classique (windows/integratedTitle).
    readonly property bool integratedTitle: String(Preferences.value("windows/integratedTitle", true)) !== "false"
    flags: integratedTitle ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window
    id: win
    width: 1040; height: 680
    minimumWidth: 640; minimumHeight: 420
    visible: true
    title: folder.title
    color: Theme.surfaceWindow
    AppearanceSync {}

    property url startUrl
    property url extractOnStart          // archive ouverte depuis le bureau ou une autre application
    property string propertiesOnStart: ""
    property string openWithOnStart: ""
    property string connectOnStart: ""
    property string previewOnStart: ""
    property string toolOnStart: ""
    property var toolFilesOnStart: []
    readonly property int rev: Preferences.revision
    // Mode d'affichage : changé directement au clic, puis enregistré (ne dépend pas de la relecture des préférences).
    property bool listView: Preferences.value("files/view", "grid") === "list"
    function setListView(on) { listView = on; Preferences.setValue("files/view", on ? "list" : "grid") }
    // Applications pour le fichier sous le menu (« Ouvrir avec », ADR 0059) ; vide pour un dossier.
    readonly property var openWithEntries: {
        if (win.current < 0 || win.inTrash) return []
        const e = folder.get(win.current)
        return e && !e.isDir && e.url.toString().startsWith("file:") ? DefaultApps.appsFor(DefaultApps.mimeOf(e.path)) : []
    }
    // Favoris (ADR 0059) : [{ name, url }] dans les préférences (files/favorites).
    property var favorites: { try { return JSON.parse(String(Preferences.value("files/favorites", "[]"))) || [] } catch (e) { return [] } }
    function isFavorite(u) { return favorites.some(f => f.url === u.toString()) }
    function saveFavorites(list) { favorites = list; Preferences.setValue("files/favorites", JSON.stringify(list)) }
    // Épingler (0.65) : dossiers et fichiers ; isDir faux = le fichier s'ouvre au clic.
    function addFavorite(u, name, isDir) {
        if (isFavorite(u)) return
        const dir = isDir === undefined ? FileOps.properties(u).isDir !== false : isDir
        const n = name || decodeURIComponent(u.toString().replace(/\/+$/, "").split("/").pop())
        saveFavorites(favorites.concat([{ name: n, url: u.toString(), isDir: dir }]))
    }
    function moveFavorite(u, d) {
        const l = favorites.slice(), i = l.findIndex(f => f.url === u.toString()), j = i + d
        if (i < 0 || j < 0 || j >= l.length) return
        const t = l[i]; l[i] = l[j]; l[j] = t; saveFavorites(l)
    }
    function removeFavorite(u) { saveFavorites(favorites.filter(f => f.url !== u.toString())) }
    // Champ de filtre ouvert (loupe ou Ctrl+F) ; il se referme quand il perd le focus en restant vide.
    property bool filterOpen: false
    function openFilter() { filterOpen = true; Qt.callLater(() => filterField.forceActiveFocus()) }
    // Taille des icônes (nouveau look, point 3) : 48 à 128 px, 64 par défaut, réglée dans la barre d'état.
    property int iconSize: Math.max(48, Math.min(128, Number(Preferences.value("files/iconSize", 64)) || 64))
    function setIconSize(v) { iconSize = v; Preferences.setValue("files/iconSize", v) }
    // Recherche dans les sous-dossiers (0.65), activée par défaut.
    property bool searchRecursive: String(Preferences.value("files/searchRecursive", true)) !== "false"
    function setSearchRecursive(on) { searchRecursive = on; Preferences.setValue("files/searchRecursive", on) }
    property bool showHiddenFiles: String(Preferences.value("files/showHidden", false)) === "true"
    function setShowHidden(on) { showHiddenFiles = on; Preferences.setValue("files/showHidden", on) }

    // ---------- État ----------
    FolderModel {
        id: folder
        url: win.startUrl
        showHidden: win.showHiddenFiles
        recursive: win.searchRecursive
        sortKey: String(Preferences.value("files/sortKey", "name"))
        sortDescending: String(Preferences.value("files/sortDescending", false)) === "true"
        onUrlChanged: { win.clearSelection(); filterField.text = ""; win.filterOpen = filterField.activeFocus }
        onCountChanged: if (win.current >= count) win.current = count - 1
    }
    // Onglets : [{ url, back, forward }] ; la barre n'apparaît qu'à partir de deux onglets.
    property var tabs: [{ url: win.startUrl, back: [], forward: [] }]
    property int tab: 0
    function saveTab() { const t = tabs.slice(); t[tab] = { url: folder.url, back: back, forward: forward }; tabs = t }
    function switchTab(i) {
        if (i < 0 || i >= tabs.length || i === tab) return
        saveTab(); tab = i
        back = tabs[i].back; forward = tabs[i].forward; folder.url = tabs[i].url
    }
    function newTab(url) { saveTab(); tabs = tabs.concat([{ url: url || folder.url, back: [], forward: [] }]); switchTab(tabs.length - 1) }
    function closeTab(i) {
        if (tabs.length <= 1) { Qt.quit(); return }
        saveTab()
        const t = tabs.slice(); t.splice(i, 1)
        const next = Math.min(i <= tab ? Math.max(0, tab - 1) : tab, t.length - 1)
        tabs = t; tab = -1; tab = next
        back = tabs[next].back; forward = tabs[next].forward; folder.url = tabs[next].url
    }
    function tabTitle(t, i) { return i === tab ? folder.title : decodeURIComponent(t.url.toString().replace(/\/$/, "").split("/").pop()) || "/" }
    property var back: []
    property var forward: []
    property var selected: ({})          // nom → true
    property int current: -1             // élément ayant le focus clavier
    property int anchor: -1              // début d'une sélection avec Maj
    property string renaming: ""         // nom en cours de renommage
    property string pendingSelect: ""    // élément à sélectionner quand il apparaîtra
    property var pendingMany: []         // plusieurs éléments à sélectionner (copies réduites, PDF, renommage)
    function selectNames(names) {
        const s = {}
        let last = -1
        for (const n of names) { const i = folder.indexOfName(n); if (i < 0) return false; s[n] = true; last = i }
        selected = s; current = last; anchor = last
        if (last >= 0) view.item.positionAt(last)
        return true
    }
    function selectLater(names) { pendingMany = names; folder.refresh(); if (selectNames(names)) pendingMany = [] }
    // Entrées sélectionnées : [{ name, url, isDir }]
    function selectedEntries() {
        const out = []
        for (let i = 0; i < folder.count; ++i) { const e = folder.get(i); if (selected[e.name]) out.push(e) }
        if (!out.length && current >= 0) out.push(folder.get(current))
        return out
    }
    // Envoyer par e-mail (ADR 0067) : photos lourdes (plus de 8 Mo) → proposer d'abord des copies réduites.
    function sendMail() {
        const files = selectedEntries().filter(e => !e.isDir)
        const imgs = files.filter(e => FileOps.isImage(e.name)).map(e => e.url)
        const others = files.filter(e => !FileOps.isImage(e.name)).map(e => e.url)
        if (imgs.length && FileOps.totalSize(imgs) > 8 * 1024 * 1024) reduceDialog.ask(imgs, true, others)
        else FileOps.sendByEmail(selectedUrls())
    }

    function go(url, keepForward) {
        if (!url || url.toString() === folder.url.toString()) return
        back = back.concat([folder.url]); if (!keepForward) forward = []
        folder.url = url
    }
    function goBack() { if (!back.length) return; forward = [folder.url].concat(forward); const u = back[back.length - 1]; back = back.slice(0, -1); folder.url = u }
    function goForward() { if (!forward.length) return; back = back.concat([folder.url]); const u = forward[0]; forward = forward.slice(1); folder.url = u }
    function goUp() { if (folder.canGoUp) { const name = folder.url.toString().split("/").pop(); go(folder.parentUrl()); pendingSelect = decodeURIComponent(name) } }

    function clearSelection() { selected = ({}); current = -1; anchor = -1; renaming = "" }
    function isSelected(name) { return selected[name] === true }
    function selectedUrls() {
        const out = []
        for (let i = 0; i < folder.count; ++i) { const e = folder.get(i); if (selected[e.name]) out.push(e.url) }
        if (!out.length && current >= 0) out.push(folder.get(current).url)
        return out
    }
    readonly property int selectedCount: Object.keys(selected).length
    function select(index, modifiers) {
        if (index < 0 || index >= folder.count) return
        const name = folder.get(index).name
        let s = Object.assign({}, selected)
        if (modifiers & Qt.ShiftModifier && anchor >= 0) {
            if (!(modifiers & Qt.ControlModifier)) s = {}
            for (let i = Math.min(anchor, index); i <= Math.max(anchor, index); ++i) s[folder.get(i).name] = true
        } else if (modifiers & Qt.ControlModifier) {
            if (s[name]) delete s[name]; else s[name] = true
            anchor = index
        } else {
            s = {}; s[name] = true; anchor = index
        }
        selected = s; current = index; renaming = ""
    }
    function selectAll() { const s = {}; for (let i = 0; i < folder.count; ++i) s[folder.get(i).name] = true; selected = s }
    function activate(index) {
        const e = folder.get(index)
        if (!e.name) return
        if (e.isDir) go(e.url)
        // Archive locale : extraite dans un dossier du même nom, ouvert ensuite (ADR 0052).
        else if (FileOps.isArchive(e.name) && e.url.toString().startsWith("file:")) FileOps.extract(e.url)
        else FileOps.open(e.url)
    }
    function paste() { if (FileOps.canPaste) conflict.ask(FileOps.clipboardUrls(), folder.url, FileOps.clipboardIsCut()) }
    // Glisser-déposer : déplacement par défaut (même disque local), copie avec Ctrl ou vers ailleurs.
    // Dépôt : on ignore les éléments déjà dans le dossier de destination (lâcher un fichier là où il
    // est créait une copie « nom (1) ») et un dossier déposé dans lui-même ou un de ses sous-dossiers.
    function parentOf(u) { const s = u.toString().replace(/\/+$/, ""); return s.slice(0, s.lastIndexOf("/")) }
    function dropUrls(urls, dest, copyRequested) {
        const d = dest.toString().replace(/\/+$/, "")
        const list = urls.filter(u => {
            const s = u.toString().replace(/\/+$/, "")
            return s !== d && parentOf(s) !== d && !d.startsWith(s + "/")
        })
        if (!list.length || win.inTrash) return
        const sameLocal = dest.toString().startsWith("file:") && list.every(u => u.toString().startsWith("file:"))
        conflict.ask(list, dest, sameLocal && !copyRequested)
    }
    function startRename() {
        if (inTrash || current < 0) return
        // Plusieurs fichiers : renommage par lot (ADR 0067).
        if (selectedCount > 1 && folder.url.toString().startsWith("file:")) {
            const list = selectedEntries()
            renameDialog.ask(list.map(e => e.url), list.map(e => e.name))
        } else renaming = folder.get(current).name
    }
    // Document vide puis renommage direct (texte, Writer, Calc, Impress).
    function newFile(name) {
        const created = FileOps.createFile(folder.url, name)
        if (created !== "") { pendingSelect = created; pendingRename = true; folder.refresh() }
    }
    function newFolder() { pendingSelect = FileOps.createFolder(folder.url, qsTr("Nouveau dossier")); pendingRename = true }
    property bool pendingRename: false
    readonly property bool inTrash: folder.url.toString().startsWith("trash:")

    Connections {
        target: folder
        function onEntriesUpdated() {
            if (win.pendingMany.length && win.selectNames(win.pendingMany)) win.pendingMany = []
            if (!win.pendingSelect) return
            const i = folder.indexOfName(win.pendingSelect)
            if (i < 0) return
            win.select(i, 0); win.pendingSelect = ""
            if (win.pendingRename) { win.pendingRename = false; win.startRename() }
            view.item.positionAt(i)
        }
    }
    Connections { target: FileOps; function onFailed(message) { banner.show(message) } }
    // Archive extraite : on ouvre le dossier créé.
    Connections { target: FileOps; function onExtracted(dir) { win.go(dir) } }
    Connections {
        target: FileOps
        function onCreated(names, kind) {
            win.selectLater(names)
            if (kind === "pdf") banner.info(names.length === 1 ? qsTr("PDF créé : « %1 »").arg(names[0]) : qsTr("%n PDF créé(s)", "", names.length),
                                            names.length === 1 ? names[0] : "")
            else if (reduceDialog.thenMail) {
                const dir = folder.url.toString().replace(/\/+$/, "")
                FileOps.sendByEmail(names.map(n => dir + "/" + encodeURIComponent(n)).concat(reduceDialog.otherUrls))
                reduceDialog.thenMail = false
            } else banner.info(qsTr("%n copie(s) réduite(s) créée(s)", "", names.length), "")
        }
        function onRenamed(names) { win.selectLater(names) }
    }
    Connections { target: FileOps; function onMounted(dir) { win.go(dir) } }
    Connections { target: FileOps; function onEjected(name) { banner.show(name ? qsTr("« %1 » peut être retiré en toute sécurité.").arg(name) : qsTr("Déconnecté.")) } }
    Connections { target: FileOps; function onCredentialsNeeded(uri, message) { connectDialog.askFor(uri, message) } }

    // ---------- Raccourcis ----------
    Shortcut { sequences: [StandardKey.Back, "Alt+Left", "Backspace"]; enabled: !win.renaming && !filterField.activeFocus && !pathBar.editing; onActivated: win.goBack() }
    Shortcut { sequences: [StandardKey.Forward, "Alt+Right"]; onActivated: win.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: win.goUp() }
    Shortcut { sequence: "Alt+Home"; onActivated: win.go(folder.urlFromText("~")) }
    Shortcut { sequence: "Ctrl+L"; onActivated: pathBar.edit() }
    Shortcut { sequences: [StandardKey.Find]; onActivated: win.openFilter() }
    // Aperçu rapide (ADR 0060).
    Shortcut {
        sequence: "Space"
        enabled: !win.renaming && !filterField.activeFocus && !pathBar.editing && !quickLook.visible
        onActivated: if (win.current >= 0 && !folder.get(win.current).isDir) quickLook.show(win.current)
    }
    Shortcut { sequence: "Alt+Return"; onActivated: properties.show(win.current >= 0 ? folder.get(win.current).url : folder.url) }
    Shortcut { sequence: "Ctrl+H"; onActivated: win.setShowHidden(!win.showHiddenFiles) }
    Shortcut { sequence: "Ctrl+Shift+N"; enabled: !win.inTrash; onActivated: win.newFolder() }
    Shortcut { sequence: "F5"; onActivated: folder.refresh() }
    Shortcut { sequences: [StandardKey.AddTab]; onActivated: win.newTab() }
    Shortcut { sequences: [StandardKey.Close]; onActivated: win.closeTab(win.tab) }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: win.switchTab((win.tab + 1) % win.tabs.length) }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: win.switchTab((win.tab + win.tabs.length - 1) % win.tabs.length) }
    Shortcut { sequence: "F2"; onActivated: win.startRename() }
    Shortcut { sequences: [StandardKey.Undo]; enabled: !win.renaming && !filterField.activeFocus; onActivated: FileOps.undoRename() }
    Shortcut { sequences: [StandardKey.SelectAll]; enabled: !win.renaming && !filterField.activeFocus; onActivated: win.selectAll() }
    Shortcut { sequences: [StandardKey.Copy]; enabled: !win.renaming && !filterField.activeFocus; onActivated: FileOps.setClipboard(win.selectedUrls(), false) }
    Shortcut { sequences: [StandardKey.Cut]; enabled: !win.renaming && !filterField.activeFocus && !win.inTrash; onActivated: FileOps.setClipboard(win.selectedUrls(), true) }
    Shortcut { sequences: [StandardKey.Paste]; enabled: !win.renaming && !filterField.activeFocus && !win.inTrash; onActivated: win.paste() }
    Shortcut { sequences: [StandardKey.Delete]; enabled: !win.renaming && !filterField.activeFocus && !win.inTrash; onActivated: FileOps.trash(win.selectedUrls()) }
    Shortcut { sequence: "Ctrl+1"; onActivated: Preferences.setValue("files/view", "grid") }
    Shortcut { sequence: "Ctrl+2"; onActivated: Preferences.setValue("files/view", "list") }

    // ---------- Barre latérale ----------
    Sidebar {
        id: sidebar
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        cornerRadius: chrome.radius
        currentUrl: folder.url
        source: folder
        // Appareil pas encore monté (ADR 0054) : monté, puis ouvert (signal FileOps.mounted).
        onOpenRequested: (url) => {
            const u = url.toString()
            if (u.startsWith("device:")) FileOps.mount(url)
            else if (u.startsWith("gvfs:")) FileOps.mountRemote(u.slice(5))
            else if (u === "connect:") connectDialog.openNew()
            else if (win.favorites.some(f => f.url === u && f.isDir === false)) FileOps.open(url)
            else win.go(url)
        }
        favorites: win.favorites
        onRemoveFavorite: (url) => win.removeFavorite(url)
        onAddFavorite: (url, name) => win.addFavorite(url, name)
        onMoveFavorite: (url, d) => win.moveFavorite(url, d)
        onEjectRequested: (url) => { if (folder.url.toString().startsWith(url.toString())) win.go(folder.urlFromText("~")); FileOps.eject(url) }
        // Corbeille : y déposer = mettre à la corbeille.
        onDropRequested: (urls, dest, copy) => dest.toString().startsWith("trash:") ? FileOps.trash(urls) : win.dropUrls(urls, dest, copy)
    }

    // ---------- Barre d'outils ----------
    Item {
        id: toolbar
        anchors { left: sidebar.right; right: parent.right; top: parent.top }
        height: 52
        Row {
            id: nav
            anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            spacing: 2
            IconButton { flat: true; iconName: "chevron-l"; toolTip: qsTr("Précédent (Alt+←)"); enabled: win.back.length > 0; onClicked: win.goBack() }
            IconButton { flat: true; iconName: "chevron-r"; toolTip: qsTr("Suivant (Alt+→)"); enabled: win.forward.length > 0; onClicked: win.goForward() }
        }
        PathBar {
            id: pathBar
            anchors { left: nav.right; leftMargin: Theme.space2; right: tools.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            model: folder
            onOpenRequested: (url) => win.go(url)
        }
        Row {
            id: tools
            anchors { right: parent.right; rightMargin: (chrome.visible ? chrome.controlsWidth : Theme.space3); verticalCenter: parent.verticalCenter }
            spacing: Theme.space2
            // Barre allégée (nouveau look, point 4) : le champ de filtre ne s'ouvre qu'à la demande
            // (loupe, Ctrl+F) et se referme vide ; vues en deux icônes ; séparateur avant les pastilles.
            Rectangle {
                id: filterBox
                // Toujours visible (améliorations 0.64) : on voit tout de suite où chercher.
                readonly property bool shown: true
                width: Math.min(220, Math.max(130, toolbar.width * 0.22)); height: 30; radius: Theme.radiusSm
                color: Theme.surfaceSunken
                border.width: filterField.activeFocus ? 2 : 1
                border.color: filterField.activeFocus ? Theme.accentForeground : Theme.border
                anchors.verticalCenter: parent.verticalCenter
                Icon { id: glass; name: "search"; width: 14; height: 14; color: Theme.textTertiary; anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter } }
                TextInput {
                    id: filterField
                    anchors { left: glass.right; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
                    color: Theme.text; font.pixelSize: Theme.fsMd; clip: true
                    selectByMouse: true
                    Accessible.name: qsTr("Filtrer ce dossier")
                    onTextChanged: folder.filter = text
                    Keys.onEscapePressed: { text = ""; win.filterOpen = false; view.forceActiveFocus() }
                    Keys.onDownPressed: { view.forceActiveFocus(); if (folder.count) win.select(0, 0) }
                    Label { visible: !filterField.text; text: qsTr("Rechercher"); level: Label.Tertiary; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            // Portée de la recherche : ce dossier seul ou aussi ses sous-dossiers.
            Rectangle {
                id: scopeChip
                visible: filterField.text !== "" && folder.url.toString().startsWith("file:")
                width: scopeLabel.implicitWidth + Theme.space3 * 2; height: 26; radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: win.searchRecursive ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20) : Theme.surfaceSunken
                border.width: 1; border.color: win.searchRecursive ? Theme.accentForeground : Theme.border
                Label { id: scopeLabel; anchors.centerIn: parent; font.pixelSize: Theme.fsXs
                        text: folder.searching ? qsTr("Recherche…") : win.searchRecursive ? qsTr("Avec les sous-dossiers") : qsTr("Ce dossier seul")
                        color: win.searchRecursive ? Theme.accentForeground : Theme.textSecondary }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.setSearchRecursive(!win.searchRecursive) }
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Chercher aussi dans les sous-dossiers")
            }
            IconButton {
                visible: !filterBox.shown
                flat: true; iconName: "search"; toolTip: qsTr("Filtrer ce dossier (Ctrl+F)")
                width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                onClicked: win.openFilter()
            }
            IconButton {
                flat: true; iconName: "grid"; toolTip: qsTr("Vue en icônes (Ctrl+1)")
                width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                highlighted: !win.listView
                onClicked: win.setListView(false)
            }
            IconButton {
                flat: true; iconName: "list"; toolTip: qsTr("Vue en liste (Ctrl+2)")
                width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                highlighted: win.listView
                onClicked: win.setListView(true)
            }
            IconButton {
                id: sortButton
                flat: true; iconName: "sliders"; toolTip: qsTr("Trier")
                width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                highlighted: sortMenu.open
                onClicked: sortMenu.show(sortButton)
            }
            IconButton { flat: true; iconName: "folder-plus"; toolTip: qsTr("Nouveau dossier (Ctrl+Maj+N)"); enabled: !win.inTrash; width: 30; height: 30; onClicked: win.newFolder(); anchors.verticalCenter: parent.verticalCenter }
            Rectangle { visible: chrome.visible && !chrome.controlsLeft; width: 1; height: 20; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
        }
        // Plus de filet sous la barre d'outils (ADR 0076) : l'espace seul sépare.
    }

    // Tri (améliorations 0.64) : dossiers toujours en premier.
    Menu {
        id: sortMenu
        parent: win.contentItem
        readonly property var keys: ["name", "modified", "size", "type"]
        model: [{ header: qsTr("Trier par") },
                { text: qsTr("Nom"), checked: folder.sortKey === "name" },
                { text: qsTr("Date de modification"), checked: folder.sortKey === "modified" },
                { text: qsTr("Taille"), checked: folder.sortKey === "size" },
                { text: qsTr("Type"), checked: folder.sortKey === "type" },
                { separator: true },
                { text: qsTr("Ordre décroissant"), checked: folder.sortDescending }]
        onTriggered: (i) => {
            open = false
            if (i >= 1 && i <= 4) Preferences.setValue("files/sortKey", keys[i - 1])
            else if (i === 6) Preferences.setValue("files/sortDescending", !folder.sortDescending)
        }
    }

    // ---------- Onglets ----------
    Row {
        id: tabBar
        visible: win.tabs.length > 1
        anchors { left: sidebar.right; right: parent.right; top: toolbar.bottom; leftMargin: Theme.space3; rightMargin: Theme.space3 }
        height: visible ? 36 : 0
        spacing: Theme.space1
        Repeater {
            model: win.tabs
            delegate: Rectangle {
                id: tabItem
                required property var modelData
                required property int index
                readonly property bool current: index === win.tab
                width: Math.min(200, (tabBar.width - (win.tabs.length - 1) * tabBar.spacing) / win.tabs.length)
                height: 28; y: 4
                radius: Theme.radiusSm
                color: current ? Theme.surfaceActive : tabMouse.containsMouse ? Theme.surfaceHover : "transparent"
                Label {
                    anchors { left: parent.left; right: closeTab.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    text: win.tabTitle(tabItem.modelData, tabItem.index)
                    font.weight: tabItem.current ? Font.DemiBold : Font.Normal; font.pixelSize: Theme.fsSm
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: tabMouse; anchors.fill: parent; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: (m) => m.button === Qt.MiddleButton ? win.closeTab(tabItem.index) : win.switchTab(tabItem.index)
                }
                IconButton {
                    id: closeTab
                    flat: true; width: 20; height: 20
                    iconName: "close"; toolTip: qsTr("Fermer l'onglet (Ctrl+W)")
                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    onClicked: win.closeTab(tabItem.index)
                }
            }
        }
    }

    // ---------- Contenu ----------
    Item {
        id: content
        anchors { left: sidebar.right; right: parent.right; top: tabBar.bottom; bottom: status.top }

        Rectangle {
            id: trashBar
            visible: win.inTrash
            width: parent.width; height: visible ? 44 : 0
            color: Theme.surfaceSunken
            Label { text: qsTr("Les éléments de la corbeille peuvent être restaurés depuis leur menu."); level: Label.Secondary; anchors { left: parent.left; leftMargin: Theme.space4; verticalCenter: parent.verticalCenter } }
            Button { text: qsTr("Vider la corbeille"); variant: Button.Secondary; enabled: folder.count > 0; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } onClicked: FileOps.emptyTrash() }
        }

        Loader {
            id: view
            anchors { left: parent.left; right: parent.right; top: trashBar.bottom; bottom: parent.bottom }
            focus: true
            sourceComponent: win.listView ? listComp : gridComp
            Keys.onPressed: (e) => {
                const cols = item && item.columns ? item.columns : 1
                let target = -1
                if (e.key === Qt.Key_Right && !win.listView) target = win.current + 1
                else if (e.key === Qt.Key_Left && !win.listView) target = win.current - 1
                else if (e.key === Qt.Key_Down) target = win.current < 0 ? 0 : win.current + cols
                else if (e.key === Qt.Key_Up) target = win.current - cols
                else if (e.key === Qt.Key_Home) target = 0
                else if (e.key === Qt.Key_End) target = folder.count - 1
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (win.current >= 0) win.activate(win.current); e.accepted = true; return }
                else if (e.key === Qt.Key_Escape) { win.clearSelection(); e.accepted = true; return }
                else if (e.text.length === 1 && e.text.trim() && !(e.modifiers & Qt.ControlModifier)) {
                    // Saisie au clavier : aller au premier élément commençant par cette lettre.
                    for (let i = 0; i < folder.count; ++i) {
                        const k = (win.current + 1 + i) % folder.count
                        if (folder.get(k).name.toLowerCase().startsWith(e.text.toLowerCase())) { target = k; break }
                    }
                } else return
                e.accepted = true
                if (target >= 0 && target < folder.count) { win.select(target, e.modifiers); item.positionAt(target) }
            }
        }
        // Dépôt dans le dossier courant (depuis Fichiers ou une autre application).
        DropArea {
            anchors.fill: view
            keys: ["text/uri-list"]
            onDropped: (drop) => { win.dropUrls(drop.urls, folder.url, drop.proposedAction === Qt.CopyAction || (drop.modifiers & Qt.ControlModifier)); drop.accept() }
        }
        Component { id: gridComp; FileGrid { model: folder; host: win; onContextMenu: (i, x, y) => win.showMenu(i, x, y, this) } }
        Component { id: listComp; FileList { model: folder; host: win; onContextMenu: (i, x, y) => win.showMenu(i, x, y, this) } }

        Column {
            anchors.centerIn: parent
            spacing: Theme.space2
            visible: folder.count === 0 && !folder.loading
            Icon { name: folder.error ? "info" : win.inTrash ? "trash" : "folder"; width: 40; height: 40; color: Theme.textTertiary; anchors.horizontalCenter: parent.horizontalCenter }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: folder.error ? folder.error : folder.filter ? qsTr("Aucun élément ne correspond à « %1 ».").arg(folder.filter)
                    : win.inTrash ? qsTr("La corbeille est vide.") : qsTr("Ce dossier est vide.")
                level: folder.error || folder.filter || win.inTrash ? Label.Secondary : Label.Primary
                font.weight: Font.DemiBold
            }
            // Dossier vide : on propose quoi y mettre.
            readonly property bool offer: !folder.error && !folder.filter && !win.inTrash
            Label {
                visible: parent.offer
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Glissez des fichiers ici, ou créez :")
                level: Label.Secondary; font.pixelSize: Theme.fsSm
            }
            Row {
                visible: parent.offer
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space2
                Button { text: qsTr("Nouveau dossier"); variant: Button.Primary; onClicked: win.newFolder() }
                Button {
                    text: qsTr("Nouveau document")
                    variant: Button.Secondary
                    visible: folder.url.toString().startsWith("file:")
                    onClicked: win.newFile(qsTr("Nouveau document") + ".odt")
                }
            }
        }

        // Bandeau d'erreur
        Rectangle {
            id: banner
            property string openName: ""
            property bool isInfo: false
            function show(msg) { isInfo = false; openName = ""; bannerText.text = msg; visible = true; bannerTimer.restart() }
            // Succès (PDF créé, copies réduites) : bordure d'accent et bouton « Ouvrir ».
            function info(msg, name) { show(msg); isInfo = true; openName = name }
            visible: false
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
            height: 40; radius: Theme.radiusMd
            color: Theme.surfaceGlassStrong
            border.width: 1; border.color: isInfo ? Theme.accent : Theme.danger
            Label { id: bannerText; anchors { left: parent.left; leftMargin: Theme.space3; right: openBanner.visible ? openBanner.left : closeBanner.left; verticalCenter: parent.verticalCenter } elide: Text.ElideRight }
            Button {
                id: openBanner
                visible: banner.openName !== ""
                text: qsTr("Ouvrir"); variant: Button.Secondary
                anchors { right: closeBanner.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                onClicked: { FileOps.open(folder.url.toString().replace(/\/+$/, "") + "/" + encodeURIComponent(banner.openName)); banner.visible = false }
            }
            IconButton { id: closeBanner; flat: true; iconName: "close"; anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter } onClicked: banner.visible = false }
            Timer { id: bannerTimer; interval: 8000; onTriggered: banner.visible = false }
        }
    }

    // ---------- Barre d'état ----------
    Item {
        id: status
        anchors { left: sidebar.right; right: parent.right; bottom: parent.bottom }
        height: 30
        Rectangle { width: parent.width; height: 1; color: Theme.border }
        Label {
            id: statusText
            anchors { left: parent.left; leftMargin: Theme.space4; verticalCenter: parent.verticalCenter }
            level: Label.Secondary; font.pixelSize: Theme.fsSm
            text: {
                const n = folder.count === 1 ? qsTr("1 élément") : qsTr("%1 éléments").arg(folder.count)
                if (win.selectedCount === 1 && win.current >= 0) { const e = folder.get(win.current); return n + " · « " + e.name + " »" + (e.sizeText ? " · " + e.sizeText : "") }
                if (win.selectedCount > 1) {
                    const size = FileOps.totalSize(win.selectedUrls())
                    return n + " · " + qsTr("%1 sélectionnés").arg(win.selectedCount) + (size > 0 ? " · " + folder.formatSize(size) : "")
                }
                return n
            }
        }
        // Éléments cachés : nombre et bouton pour les afficher ou les masquer (Ctrl+H).
        Label {
            id: hiddenHint
            visible: folder.hiddenCount > 0 && !win.inTrash
            anchors { left: statusText.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            text: (win.showHiddenFiles ? qsTr("Masquer les %1 éléments cachés") : qsTr("%1 éléments cachés · Afficher")).arg(folder.hiddenCount)
            color: Theme.accentForeground; font.pixelSize: Theme.fsSm
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.setShowHidden(!win.showHiddenFiles) }
            Accessible.role: Accessible.Button
            Accessible.name: text
        }
        // Curseur « Taille » des icônes (vue en icônes, caché pendant une opération).
        Row {
            visible: !FileOps.busy && !win.listView
            anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
            spacing: Theme.space2
            Label { text: qsTr("Taille"); level: Label.Secondary; font.pixelSize: Theme.fsSm; anchors.verticalCenter: parent.verticalCenter }
            Slider {
                width: 120; height: 14; anchors.verticalCenter: parent.verticalCenter
                from: 48; to: 128; stepSize: 8; snap: true
                value: win.iconSize
                Accessible.name: qsTr("Taille des icônes")
                onMoved: (v) => win.setIconSize(v)
            }
        }
        Row {
            visible: FileOps.busy
            anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
            spacing: Theme.space2
            Label { text: FileOps.task; level: Label.Secondary; font.pixelSize: Theme.fsSm; anchors.verticalCenter: parent.verticalCenter }
            Rectangle {
                visible: FileOps.progress >= 0
                width: 100; height: 4; radius: 2; color: Theme.surfaceActive; anchors.verticalCenter: parent.verticalCenter
                Rectangle { width: parent.width * Math.max(0.04, FileOps.progress / 100); height: parent.height; radius: 2; color: Theme.accent }
            }
        }
    }

    // ---------- Menu contextuel ----------
    // --tool : sélectionne les fichiers donnés (dossier chargé) puis lance l'outil.
    property int startToolTries: 0
    function runStartTool() {
        if (!selectNames(toolFilesOnStart)) { if (++startToolTries < 40) startToolTimer.start(); return }
        switch (toolOnStart) {
        case "pdf": FileOps.convertToPdf(selectedUrls()); break
        case "reduce": reduceDialog.ask(selectedUrls(), false); break
        case "rename": startRename(); break
        case "mail": sendMail(); break
        }
    }
    Timer { id: startToolTimer; interval: 50; onTriggered: win.runStartTool() }
    function toolEntries() {
        const list = selectedEntries()
        if (!list.length) return []
        const files = list.filter(e => !e.isDir)
        const out = []
        if (files.length && files.every(e => FileOps.isOfficeDocument(e.name) || FileOps.isImage(e.name))) out.push({ text: qsTr("Convertir en PDF"), act: "pdf" })
        if (files.length === list.length && files.every(e => FileOps.isImage(e.name))) out.push({ text: qsTr("Réduire ou convertir…"), act: "reduce" })
        if (files.length === list.length) out.push({ text: qsTr("Envoyer par e-mail"), act: "mail" })
        return out
    }
    function showMenu(index, x, y, source) {
        if (index >= 0 && !isSelected(folder.get(index).name)) select(index, 0)
        if (index < 0) clearSelection()
        const p = source.mapToItem(menuLayer, x, y)
        contextMenu.target = index
        contextMenu.anchorItem = null
        contextMenu.anchorRect = Qt.rect(p.x, p.y, 1, 1)
        contextMenu.show()
    }
    Item {
        id: menuLayer
        anchors.fill: parent
        z: 100
        Menu {
            id: contextMenu
            property int target: -1
            readonly property bool onItem: target >= 0
            readonly property var entries: win.inTrash
                ? (onItem ? [{ text: qsTr("Restaurer"), act: "restore" }, { separator: true }, { text: qsTr("Supprimer définitivement"), act: "delete" }]
                          : [{ text: qsTr("Vider la corbeille"), act: "empty", enabled: folder.count > 0 }])
                : onItem
                ? [{ text: win.openWithEntries.length ? qsTr("Ouvrir avec %1").arg(win.openWithEntries[0].name) : qsTr("Ouvrir"), act: "open", shortcut: qsTr("Entrée") }].concat(
                   // Ouvrir avec (ADR 0059) : autres applications capables d'ouvrir ce fichier, puis « Autre application… ».
                   win.openWithEntries.slice(1, 4).map(a => ({ text: qsTr("Ouvrir avec %1").arg(a.name), act: "openwith", app: a.id })),
                   win.openWithEntries.length ? [{ text: qsTr("Autre application…"), act: "openother" }] : [],
                   win.current >= 0 && folder.get(win.current).isDir ? [{ text: qsTr("Ouvrir dans un nouvel onglet"), act: "tab" }] : [],
                   win.current >= 0 && folder.get(win.current).location ? [{ text: qsTr("Afficher dans son dossier"), act: "reveal" }] : [],
                   win.current >= 0 && !win.inTrash ? [win.isFavorite(folder.get(win.current).url) ? { text: qsTr("Détacher de la barre latérale"), act: "unfav" }
                                                                                       : { text: qsTr("Épingler dans la barre latérale"), act: "fav" }] : []).concat(
                   // Archives (ADR 0052) : extraire une archive, compresser la sélection.
                   folder.url.toString().startsWith("file:") ? (win.selectedCount <= 1 && win.current >= 0 && FileOps.isArchive(folder.get(win.current).name)
                       ? [{ separator: true }, { text: qsTr("Extraire ici"), act: "extract" }]
                       : [{ separator: true }, { text: qsTr("Compresser en .zip"), act: "zip" }]) : []).concat(
                   // Outils du quotidien (ADR 0067).
                   folder.url.toString().startsWith("file:") ? win.toolEntries() : []).concat([
                   { separator: true },
                   { text: qsTr("Couper"), act: "cut", shortcut: "Ctrl+X" },
                   { text: qsTr("Copier"), act: "copy", shortcut: "Ctrl+C" },
                   { text: qsTr("Coller"), act: "paste", shortcut: "Ctrl+V", enabled: FileOps.canPaste },
                   { separator: true },
                   { text: qsTr("Renommer…"), act: "rename", shortcut: "F2" },
                   { text: qsTr("Mettre à la corbeille"), act: "trash", shortcut: qsTr("Suppr") },
                   { separator: true },
                   { text: qsTr("Propriétés"), act: "props", shortcut: "Alt+Entrée", enabled: win.selectedCount <= 1 }])
                : [{ text: qsTr("Nouveau dossier"), act: "mkdir", shortcut: "Ctrl+Maj+N" }].concat(folder.url.toString().startsWith("file:") ? [
                   { text: qsTr("Nouveau document texte"), act: "new", file: qsTr("Nouveau document") + ".txt" },
                   { text: qsTr("Nouveau document Writer"), act: "new", file: qsTr("Nouveau document") + ".odt" },
                   { text: qsTr("Nouveau classeur Calc"), act: "new", file: qsTr("Nouveau classeur") + ".ods" },
                   { text: qsTr("Nouvelle présentation Impress"), act: "new", file: qsTr("Nouvelle présentation") + ".odp" }] : []).concat([
                   { separator: true },
                   { text: qsTr("Coller"), act: "paste", shortcut: "Ctrl+V", enabled: FileOps.canPaste },
                   { separator: true },
                   { text: qsTr("Afficher les fichiers cachés"), act: "hidden", checked: folder.showHidden, shortcut: "Ctrl+H" },
                   { text: qsTr("Ouvrir un terminal ici"), act: "terminal" },
                   { separator: true },
                   { text: qsTr("Propriétés du dossier"), act: "props" }])
            model: entries
            onTriggered: (i, e) => {
                switch (e.act) {
                case "open": win.activate(win.current); break
                case "openwith": DefaultApps.openWith(e.app, folder.get(win.current).path); break
                case "openother": openWith.ask(folder.get(win.current).path); break
                case "props": properties.show(contextMenu.onItem ? folder.get(win.current).url : folder.url); break
                case "fav": { const e = folder.get(win.current); win.addFavorite(e.url, e.displayName, e.isDir); break }
                case "reveal": { const e = folder.get(win.current); const u = e.url.toString(); win.go(u.slice(0, u.lastIndexOf("/"))); win.pendingSelect = e.displayName; break }
                case "unfav": win.removeFavorite(folder.get(win.current).url); break
                case "tab": win.newTab(folder.get(win.current).url); break
                case "cut": FileOps.setClipboard(win.selectedUrls(), true); break
                case "copy": FileOps.setClipboard(win.selectedUrls(), false); break
                case "paste": win.paste(); break
                case "rename": win.startRename(); break
                case "trash": FileOps.trash(win.selectedUrls()); break
                case "mkdir": win.newFolder(); break
                case "new": win.newFile(e.file); break
                case "extract": FileOps.extract(folder.get(win.current).url); break
                case "zip": { const z = FileOps.compress(win.selectedUrls(), folder.url); if (z !== "") { win.pendingSelect = z } break }
                case "pdf": FileOps.convertToPdf(win.selectedUrls()); break
                case "reduce": reduceDialog.ask(win.selectedUrls(), false); break
                case "mail": win.sendMail(); break
                case "hidden": win.setShowHidden(!win.showHiddenFiles); break
                case "terminal": FileOps.openTerminal(folder.url); break
                case "empty": FileOps.emptyTrash(); break
                case "restore": FileOps.restore(win.selectedUrls()); break
                case "delete": FileOps.deletePermanently(win.selectedUrls()); break
                }
                view.forceActiveFocus()
            }
        }
    }

    ConflictDialog { id: conflict }
    ReduceDialog { id: reduceDialog }
    RenameDialog { id: renameDialog }
    OpenWithDialog { id: openWith }
    ConnectDialog { id: connectDialog }
    QuickLook { id: quickLook; model: folder; onMoved: (i) => win.select(i, 0) }
    PropertiesDialog { id: properties; model: folder; onChangeApp: (path) => openWith.ask(path) }

    Component.onCompleted: {
        view.forceActiveFocus()
        if (extractOnStart.toString() !== "") FileOps.extract(extractOnStart)
        if (propertiesOnStart !== "") properties.show("file://" + propertiesOnStart)
        if (openWithOnStart !== "") openWith.ask(openWithOnStart)
        if (previewOnStart !== "") Qt.callLater(() => { for (let i = 0; i < folder.count; ++i) if (folder.get(i).path === previewOnStart) { win.select(i, 0); quickLook.show(i) } })
        if (toolOnStart !== "") Qt.callLater(win.runStartTool)
        if (connectOnStart === "new") connectDialog.openNew()
        else if (connectOnStart !== "") connectDialog.askFor(connectOnStart, "")
    }
    WindowChrome {
        id: chrome
        visible: parent.Window.window ? parent.Window.window.integratedTitle : true
        // Coins arrondis sans masque (ADR 0069) : la barre latérale porte les coins de gauche.
        roundContent: String(Preferences.value("windows/roundedCorners", true)) !== "false"
    }
}
