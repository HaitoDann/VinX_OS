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
    property var items: []          // résultats aplatis : { kind, title, subtitle, glyph, appId, run }
    property int selected: 0
    signal done()

    function reset() {
        launcher = false
        category = "all"
        field.text = ""
        apps = Applications.all()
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
            { title: qsTr("Verrouiller l'écran"), glyph: "lock", keys: "verrouiller ecran session", run: () => Session.lock() }
        ]
    }

    function refresh() {
        const q = fold(field.text.trim())
        const out = []
        if (q !== "") {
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
            for (const r of ranked.slice(0, 6))
                out.push({ kind: qsTr("Applications"), title: r.a.name, subtitle: r.a.genericName, appId: r.a.id, run: () => Applications.launch(r.a.id) })
            for (const act of actions())
                if (act.available !== false && (fold(act.title).includes(q) || act.keys.includes(q)))
                    out.push({ kind: qsTr("Réglages"), title: act.title, glyph: act.glyph, run: act.run })
            for (const f of FileSearch.search(field.text, 6))
                out.push({ kind: qsTr("Fichiers"), title: f.name, subtitle: f.folder, glyph: "doc", run: () => FileSearch.open(f.path) })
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
            anchors { left: lens.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily
            font.pixelSize: 18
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
                if (!search.launcher) return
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
                text: qsTr("Rechercher des applications, fichiers, réglages…")
                level: Label.Tertiary
                font.pixelSize: 18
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
                            color: search.category === modelData.id ? Theme.accentForeground : Theme.text }
                    MouseArea { id: catMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { search.category = modelData.id; search.gridIndex = 0; field.forceActiveFocus() } }
                }
            }
        }
        GridView {
            id: grid
            readonly property int columns: 6
            width: parent.width
            cellWidth: width / columns
            cellHeight: 96
            height: Math.min(Math.ceil(count / columns), 4) * cellHeight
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
                Column {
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
                text: row.modelData.kind.toUpperCase()
                level: Label.Tertiary
                font.pixelSize: Theme.fsXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.5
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
