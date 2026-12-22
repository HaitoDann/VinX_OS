import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Files
import Vinx.System

// Barre latérale : emplacements, puis appareils (disques, clés USB, réseau).
Rectangle {
    id: root
    property url currentUrl
    property FolderModel source
    signal openRequested(url url)
    signal ejectRequested(url url)
    signal removeFavorite(url url)
    signal addFavorite(url url, string name)
    signal moveFavorite(url url, int delta)
    // Favoris (ADR 0059) : [{ name, url }], insérés entre les emplacements et les appareils.
    property var favorites: []
    readonly property var entries: {
        const fav = favorites.map(f => ({ name: f.name, url: f.url, icon: f.isDir === false ? "doc" : "folder", section: qsTr("Épinglés"), favorite: true }))
        const i = places.findIndex(p => p.section !== places[0].section)
        return i < 0 ? places.concat(fav) : places.slice(0, i).concat(fav, places.slice(i))
    }
    signal dropRequested(var urls, url dest, bool copy)

    width: 210
    // Couleur de chaque emplacement personnel (mêmes teintes que les icônes de dossiers, ADR 0070).
    readonly property var tint: ({
        home: Theme.accentForeground, doc: "#4C8BE6", download: "#19C2B6",
        image: "#F06A57", music: "#F0A22E", video: "#E2457F"
    })
    // Coins de gauche arrondis comme la fenêtre (ADR 0069) : fond arrondi + pièce carrée à droite.
    property int cornerRadius: 0
    color: "transparent"
    // Barre latérale flottante (ADR 0076) : les boutons de fenêtre se posent dans son coin.
    FloatingSidebar { id: floating }
    property var places: source ? source.places() : []
    // Rafraîchit la liste des disques (branchement d'une clé USB).
    Timer { interval: 4000; running: true; repeat: true; onTriggered: { const p = root.source.places(); if (JSON.stringify(p) !== JSON.stringify(root.places)) root.places = p } }


    // Deux vues (améliorations 0.64) : emplacements, ou arborescence des dossiers.
    property bool treeMode: String(Preferences.value("files/sidebarTree", false)) === "true"
    function setTreeMode(on) { treeMode = on; Preferences.setValue("files/sidebarTree", on) }
    Row {
        id: modeSwitch
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Theme.space2 + floating.inset; rightMargin: Theme.space2 + floating.inset; topMargin: floating.topInset }
        height: 30
        spacing: 2
        Repeater {
            model: [qsTr("Emplacements"), qsTr("Arborescence")]
            delegate: Rectangle {
                required property string modelData
                required property int index
                readonly property bool on: (index === 1) === root.treeMode
                width: (modeSwitch.width - 2) / 2; height: 26; radius: 13
                color: on ? Theme.surfaceActive : modeMouse.containsMouse ? Theme.surfaceHover : "transparent"
                Label { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.fsXs; font.weight: parent.on ? Font.DemiBold : Font.Normal
                        color: parent.on ? Theme.text : Theme.textSecondary }
                MouseArea { id: modeMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.setTreeMode(parent.index === 1) }
                Accessible.role: Accessible.Button
                Accessible.name: modelData
            }
        }
    }

    // ---------- Arborescence ----------
    // Lignes à plat [{ name, url, depth, hasChildren }] ; sous-dossiers lus à l'ouverture d'un nœud (FolderModel.subfolders).
    property var expanded: ({})
    property var childCache: ({})
    property var treeRows: []
    readonly property url homeUrl: source ? source.urlFromText("~") : ""
    function children(u) {
        const k = u.toString()
        if (!childCache[k]) childCache[k] = source.subfolders(u, false)
        return childCache[k]
    }
    function rebuildTree() {
        if (!source || !treeMode) return
        const rows = []
        const walk = (node, depth) => {
            rows.push({ name: node.name, url: node.url, depth: depth, hasChildren: node.hasChildren })
            if (expanded[node.url.toString()]) for (const c of children(node.url)) walk(c, depth + 1)
        }
        walk({ name: qsTr("Dossier personnel"), url: homeUrl, hasChildren: true }, 0)
        walk({ name: qsTr("Système de fichiers"), url: "file:///", hasChildren: true }, 0)
        treeRows = rows
    }
    function toggleNode(u) {
        const e = Object.assign({}, expanded); const k = u.toString()
        if (e[k]) delete e[k]; else { e[k] = true; delete childCache[k] }
        expanded = e; rebuildTree()
    }
    // Ouvre les dossiers parents du dossier affiché, pour qu'il soit visible dans l'arborescence.
    function revealCurrent() {
        if (!source || !treeMode) return
        const cur = currentUrl.toString(), e = Object.assign({}, expanded)
        const home = homeUrl.toString()
        const base = cur.startsWith(home + "/") || cur === home ? home : "file://"
        if (cur.startsWith("file:")) {
            const parts = cur.slice(base.length).split("/").filter(x => x !== "")
            let acc = base === "file://" ? "file:///" : base
            e[acc] = true
            for (let i = 0; i < parts.length - 1; ++i) { acc = acc.replace(/\/$/, "") + "/" + parts[i]; e[acc] = true }
        }
        expanded = e
        rebuildTree()
    }
    onCurrentUrlChanged: revealCurrent()
    onTreeModeChanged: revealCurrent()
    Component.onCompleted: revealCurrent()

    ListView {
        id: tree
        visible: root.treeMode
        clip: true
        anchors { fill: parent; margins: Theme.space2 + floating.inset; topMargin: modeSwitch.y + modeSwitch.height + Theme.space2; bottomMargin: diskInfo.height + Theme.space3 + floating.inset }
        model: root.treeRows
        spacing: 1
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: node
            required property var modelData
            readonly property bool active: modelData.url.toString() === root.currentUrl.toString()
            readonly property bool open: !!root.expanded[modelData.url.toString()]
            width: ListView.view.width; height: 28
            radius: 8
            color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.dark ? 0.24 : 0.18) : nodeMouse.containsMouse ? Theme.surfaceHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            MouseArea {
                id: nodeMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (m) => {
                    if (m.button === Qt.RightButton) { treeMenu.target = node.modelData.url; treeMenu.name = node.modelData.name; treeMenu.show(node) }
                    else root.openRequested(node.modelData.url)
                }
                onDoubleClicked: if (node.modelData.hasChildren) root.toggleNode(node.modelData.url)
            }
            Row {
                anchors { left: parent.left; leftMargin: 2 + node.modelData.depth * 14; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 4
                Item {
                    width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                    Icon { visible: node.modelData.hasChildren; anchors.centerIn: parent; name: "chevron-r"; width: 12; height: 12; color: Theme.textSecondary
                           rotation: node.open ? 90 : 0
                           Behavior on rotation { NumberAnimation { duration: Theme.durFast } } }
                    MouseArea { anchors.fill: parent; enabled: node.modelData.hasChildren; onClicked: root.toggleNode(node.modelData.url) }
                    Accessible.role: Accessible.Button
                    Accessible.name: node.open ? qsTr("Replier") : qsTr("Déplier")
                }
                Icon { name: node.modelData.depth === 0 && node.modelData.url.toString() !== "file:///" ? "home" : node.modelData.depth === 0 ? "drive" : "folder"
                       width: 14; height: 14; anchors.verticalCenter: parent.verticalCenter
                       color: node.active ? Theme.accentForeground : Theme.textSecondary }
                Label { text: node.modelData.name; elide: Text.ElideRight; font.pixelSize: Theme.fsSm
                        width: parent.width - 40 - node.modelData.depth * 14; anchors.verticalCenter: parent.verticalCenter
                        color: node.active ? Theme.accentForeground : Theme.text; font.weight: node.active ? Font.DemiBold : Font.Normal }
            }
            DropArea {
                id: nodeDrop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: (d) => { root.dropRequested(d.urls, node.modelData.url, d.proposedAction === Qt.CopyAction || (d.modifiers & Qt.ControlModifier)); d.accept() }
            }
            border.width: nodeDrop.containsDrag ? 2 : 0
            border.color: Theme.accentForeground
        }
    }

    ListView {
        visible: !root.treeMode
        clip: true
        anchors { fill: parent; margins: Theme.space2 + floating.inset; topMargin: modeSwitch.y + modeSwitch.height + Theme.space2; bottomMargin: diskInfo.height + Theme.space3 + floating.inset }
        model: root.entries
        spacing: 1
        // Déposer un dossier ou un fichier sous la liste : il est épinglé.
        footer: Rectangle {
            width: ListView.view.width
            height: pinDrop.containsDrag ? 40 : 24
            radius: 10
            color: pinDrop.containsDrag ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"
            border.width: pinDrop.containsDrag ? 1 : 0
            border.color: Theme.accentForeground
            Label { anchors.centerIn: parent; visible: pinDrop.containsDrag; text: qsTr("Déposer ici pour épingler"); font.pixelSize: Theme.fsSm; color: Theme.accentForeground }
            DropArea {
                id: pinDrop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: (d) => { for (const u of d.urls) root.addFavorite(u, ""); d.accept(Qt.LinkAction) }
            }
        }
        boundsBehavior: Flickable.StopAtBounds
        section.property: "section"
        section.delegate: Label {
            required property string section
            text: section
            level: Label.Tertiary; font.pixelSize: Theme.fsXs
            height: 30; leftPadding: Theme.space2; verticalAlignment: Text.AlignVCenter
        }
        delegate: Rectangle {
            id: place
            required property var modelData
            readonly property bool active: modelData.url.toString() === root.currentUrl.toString()
            width: ListView.view.width; height: 32
            // Sélection en pilule verte douce (nouveau look, point 5).
            radius: height / 2
            color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.dark ? 0.24 : 0.18) : mouse.containsMouse ? Theme.surfaceHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Row {
                anchors { left: parent.left; leftMargin: Theme.space2; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                // Pastille de couleur aux couleurs des dossiers (ADR 0070, maquette 8) ; autres emplacements
                // (corbeille, disques, réseau, favoris) : pastille grise.
                Rectangle {
                    width: 22; height: 22; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.tint[place.modelData.icon] || (Theme.dark ? "#4A524E" : "#8A948F")
                    Icon { anchors.centerIn: parent; name: place.modelData.icon; width: 14; height: 14; color: "#FFFFFF" }
                }
                Label { text: place.modelData.name; color: place.active ? Theme.accentForeground : Theme.text; font.weight: place.active ? Font.DemiBold : Font.Normal; elide: Text.ElideRight; width: parent.width - (place.modelData.ejectable ? 62 : 36); anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (m) => {
                    if (m.button === Qt.RightButton) {
                        if (place.modelData.favorite) { favMenu.target = place.modelData.url; favMenu.show(place) }
                    } else root.openRequested(place.modelData.url)
                }
            }
            // Clé USB ou disque externe monté : bouton d'éjection.
            IconButton {
                visible: place.modelData.ejectable === true
                flat: true; iconName: "arrow-up"; toolTip: qsTr("Éjecter")
                width: 26; height: 26
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                onClicked: root.ejectRequested(place.modelData.url)
            }
            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: (d) => { root.dropRequested(d.urls, place.modelData.url, d.proposedAction === Qt.CopyAction || (d.modifiers & Qt.ControlModifier)); d.accept() }
            }
            border.width: drop.containsDrag ? 2 : 0
            border.color: Theme.accentForeground
        }
    }

    // Espace disque : en bas de la barre, mis à jour avec les emplacements.
    Column {
        id: diskInfo
        property string summary: root.source ? (root.places, root.source.homeDiskSummary()) : ""
        // Part occupée (0 à 1) : barre de progression, rouge au-delà de 90 % (nouveau look, point 5).
        property real used: root.source ? (root.places, root.source.homeDiskUsage()) : -1
        visible: summary !== ""
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
        spacing: 4
        Label { text: qsTr("Disque"); level: Label.Tertiary; font.pixelSize: Theme.fsXs }
        Rectangle {
            visible: diskInfo.used >= 0
            width: parent.width; height: 6; radius: 3
            color: Theme.surfaceActive
            Accessible.role: Accessible.ProgressBar
            Accessible.name: qsTr("Espace disque utilisé")
            Rectangle {
                width: Math.max(height, parent.width * Math.min(1, diskInfo.used)); height: parent.height; radius: 3
                color: diskInfo.used > 0.9 ? Theme.danger : Theme.accent
            }
        }
        Label { text: diskInfo.summary; level: Label.Secondary; font.pixelSize: Theme.fsSm; width: parent.width; elide: Text.ElideRight }
    }

    // Clic droit sur un favori.
    Menu {
        id: favMenu
        parent: root.Window.contentItem
        property url target
        model: [{ text: qsTr("Monter") }, { text: qsTr("Descendre") }, { separator: true }, { text: qsTr("Détacher de la barre latérale") }]
        onTriggered: (i) => {
            open = false
            if (i === 0) root.moveFavorite(target, -1)
            else if (i === 1) root.moveFavorite(target, 1)
            else if (i === 3) root.removeFavorite(target)
        }
    }
    // Clic droit sur un dossier de l'arborescence : l'épingler.
    Menu {
        id: treeMenu
        parent: root.Window.contentItem
        property url target
        property string name
        model: [{ text: root.favorites.some(f => f.url === treeMenu.target.toString()) ? qsTr("Détacher de la barre latérale") : qsTr("Épingler dans la barre latérale") }]
        onTriggered: {
            open = false
            if (root.favorites.some(f => f.url === target.toString())) root.removeFavorite(target)
            else root.addFavorite(target, name)
        }
    }
}
