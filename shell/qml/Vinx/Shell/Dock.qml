import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import "AppStyle.js" as AppStyle

// Dock centré en bas (ou à gauche, vertical) : applications épinglées | séparateur | applications ouvertes non épinglées.
// Remplit sa fenêtre ; le plateau est ancré en bas. screenOffset convertit vers les coordonnées écran.
Item {
    id: dock
    property var backend: Tasks.backend
    readonly property int rev: Preferences.revision
    // Réglages (Paramètres → Dock) : taille des icônes 40–64 px, agrandissement au survol.
    readonly property int iconSize: { rev; return Math.max(40, Math.min(64, Number(Preferences.value("dock/iconSize", Theme.dockIcon)))) }
    // Position (Paramètres → Dock) : en bas (par défaut) ou à gauche, vertical. L'agrandissement
    // au survol n'existe qu'en bas.
    readonly property bool vertical: { rev; return String(Preferences.value("dock/position", "bottom")) === "left" }
    readonly property bool magnify: { rev; const v = Preferences.value("dock/magnify", true); return !vertical && (v === true || v === "true") }
    property point screenOffset: Qt.point(0, 0)
    readonly property real margin: Theme.space2
    readonly property real plateHeight: iconSize + Theme.space3 + 2
    // Hauteur réservée en bas de l'écran (zone que les fenêtres agrandies ne recouvrent pas).
    readonly property int reservedHeight: plateHeight + margin * 2

    // Masquage automatique (Paramètres → Dock) : le dock glisse sous le bord de l'écran et
    // revient quand le pointeur touche le bas de l'écran. Il ne réserve alors plus de place.
    // Masquage (ADR 0083) : "never", "fullscreen" (par défaut : le dock s'efface quand la fenêtre active
    // passe en plein écran) ou "always" (le dock n'apparaît que quand le pointeur touche le bas).
    // Ancienne clé booléenne dock/autohide reprise : vrai = "always".
    readonly property string hideMode: {
        rev
        const m = String(Preferences.value("dock/hide", ""))
        if (m === "never" || m === "fullscreen" || m === "always") return m
        const v = Preferences.value("dock/autohide", false)
        return (v === true || v === "true") ? "always" : "fullscreen"
    }
    readonly property bool autohide: hideMode === "always" || (hideMode === "fullscreen" && !!backend && !!backend.activeFullScreen)
    // Îlots (ADR 0083) : lecteur média à gauche, Téléchargements et corbeille à droite (en bas seulement).
    readonly property bool islands: { rev; const v = Preferences.value("dock/islands", true); return !vertical && (v === true || v === "true") }
    // Arrivée (ADR 0061) : le dock monte juste après la barre.
    property bool shown: !ShellState.arriving
    property bool instantHide: false
    Connections {
        target: ShellState
        function onArrivingChanged() {
            if (ShellState.arriving) { arrivalShow.stop(); dock.instantHide = true; dock.shown = false; dock.instantHide = false }
            else arrivalShow.restart()
        }
    }
    Timer { id: arrivalShow; interval: Theme.reduceMotion ? 0 : 800; onTriggered: dock.shown = dock.wantShown }
    readonly property bool wantShown: !autohide || hover.hovered || ShellState.openPanel === "dock"
    onWantShownChanged: if (wantShown) { hideDelay.stop(); shown = true } else hideDelay.restart()
    onAutohideChanged: shown = wantShown
    Timer { id: hideDelay; interval: 700; onTriggered: dock.shown = dock.wantShown }
    property real hideOffset: shown ? 0 : reservedHeight + 8   // vers le bas, ou vers la gauche en vertical
    Behavior on hideOffset { enabled: !dock.instantHide; NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutCubic } }
    // Lus par vinx-shell (main.cpp) : zone réservée et zone qui reçoit le pointeur.
    readonly property int exclusiveZone: autohide ? 0 : reservedHeight
    // Affiché : seulement le plateau, prolongé jusqu'au bord de l'écran (cible facile à atteindre).
    // La fenêtre est plus grande (agrandissement, infobulle) : sans ce masque, la bande transparente
    // au-dessus et autour du plateau captait les clics destinés au bas des fenêtres.
    readonly property rect inputRect: shown
        ? (vertical ? Qt.rect(0, plate.y, plate.x + plate.width, plate.height)
                    : Qt.rect(plate.x, plate.y, plate.width, height - plate.y))
        : vertical ? Qt.rect(0, 0, 4, height) : Qt.rect(0, height - 4, width, 4)
    // Zones qui reçoivent le pointeur : le plateau et les îlots visibles.
    // Liste plate [x, y, w, h, ...] : un tableau de rect JS n'arrive pas en QRectF côté C++
    // (les îlots ne recevaient aucun clic en 0.62.0).
    readonly property var inputRects: {
        const r = [inputRect.x, inputRect.y, inputRect.width, inputRect.height]
        if (shown && mediaIsland.visible) r.push(mediaIsland.x, mediaIsland.y, mediaIsland.width, height - mediaIsland.y)
        if (shown && placesIsland.visible) r.push(placesIsland.x, placesIsland.y, placesIsland.width, height - placesIsland.y)
        return r
    }
    readonly property string downloadsPath: {
        const d = Session.capture("xdg-user-dir", ["DOWNLOAD"]).trim()
        return d !== "" ? d : Session.environment("HOME") + "/Downloads"
    }

    // Icône à la position i (tests, aperçu).
    function itemAt(i) { const c = rep.itemAt(i); return c ? c.children[1] : null }

    function rectOf(it) {
        const p = it.mapToItem(null, 0, 0)
        return Qt.rect(p.x + screenOffset.x, p.y + screenOffset.y, it.width, it.height)
    }

    // Concentration (ADR 0072) : dock atténué tant que le pointeur ne s'en approche pas.
    opacity: ShellState.focusing && !dockHover.hovered ? 0.45 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
    HoverHandler { id: dockHover }

    Surface {
        id: plate
        kind: Surface.Glass
        elevation: 1
        radius: Theme.radiusXl
        height: dock.vertical ? row.height + Theme.space3 * 2 : dock.plateHeight
        width: dock.vertical ? dock.plateHeight : row.width + Theme.space3 * 2
        x: dock.vertical ? dock.margin : (parent.width - width) / 2
        y: dock.vertical ? (parent.height - height) / 2 : parent.height - height - dock.margin
        transform: Translate { x: dock.vertical ? -dock.hideOffset : 0; y: dock.vertical ? 0 : dock.hideOffset }
        // Verre (ADR 0076) : filet clair intérieur qui détache le plateau du fond.
        Rectangle {
            anchors { fill: parent; margins: 1 }
            radius: plate.radius - 1
            color: "transparent"
            visible: Theme.glass && !Theme.highContrast
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.70)
        }
    }

    // Position du pointeur dans le dock (coordonnées du Dock), pour l'agrandissement.
    HoverHandler { id: hover }

    Grid {
        id: row
        spacing: Theme.space2
        columns: dock.vertical ? 1 : -1
        rows: dock.vertical ? -1 : 1
        verticalItemAlignment: Grid.AlignBottom
        horizontalItemAlignment: Grid.AlignHCenter
        x: dock.vertical ? plate.x + (plate.width - width) / 2 : (parent.width - width) / 2
        y: dock.vertical ? plate.y + Theme.space3 : plate.y + plate.height - height - Theme.space2 - 2
        transform: Translate { x: dock.vertical ? -dock.hideOffset : 0; y: dock.vertical ? 0 : dock.hideOffset }

        Repeater {
            id: rep
            model: dock.backend ? dock.backend.model : null
            delegate: Grid {
                id: cell
                required property int index
                required property var model
                spacing: Theme.space2
                columns: dock.vertical ? 1 : -1
                rows: dock.vertical ? -1 : 1
                verticalItemAlignment: Grid.AlignVCenter
                horizontalItemAlignment: Grid.AlignHCenter

                // Séparateur avant la première application ouverte non épinglée.
                Rectangle {
                    visible: cell.index === dock.backend.pinnedCount && cell.index > 0
                    width: dock.vertical ? dock.iconSize - 8 : 1
                    height: dock.vertical ? 1 : dock.iconSize - 8
                    color: Theme.borderStrong
                }
                DockItem {
                    id: icon
                    appId: AppStyle.normalizeId(cell.model.AppId, cell.model.LauncherUrlWithoutIcon)
                    appName: cell.model.AppName || cell.model.display || appId
                    running: !!cell.model.IsWindow || cell.model.ChildCount > 0
                    active: !!cell.model.IsActive
                    windows: cell.model.ChildCount > 0 ? cell.model.ChildCount : (cell.model.IsWindow ? 1 : 0)
                    windowStates: dock.backend && dock.backend.windows ? (dock.backend.revision, dock.backend.windows(cell.index)) : []
                    magnify: dock.magnify
                    base: dock.iconSize
                    // Repère fixe (le dock), pas la rangée : la rangée se recentre quand les icônes
                    // grossissent, ce qui faisait boucler la taille (avertissement à chaque mouvement).
                    coordItem: dock
                    pointerX: hover.hovered ? hover.point.position.x : -1
                    onClicked: {
                        // Plusieurs fenêtres : liste pour choisir (les réduites y sont marquées).
                        if (windowStates.length > 1) {
                            ShellState.openWindowList(cell.index, appName, dock.rectOf(icon),
                                                      Window.window && Window.window.screen ? Window.window.screen.name : "")
                            return
                        }
                        ShellState.close()
                        dock.backend.activate(cell.index)
                    }
                    onContextRequested: ShellState.openDockMenu(cell.index, appName, running, dock.backend.isPinned(cell.index), dock.rectOf(icon),
                                                                 Window.window && Window.window.screen ? Window.window.screen.name : "")
                    onHoveredChanged: if (hovered) tip.show(icon); else if (tip.target === icon) tip.target = null
                }
            }
        }
    }

    // Infobulle au-dessus de l'icône survolée : pastille sombre (ADR 0076).
    Rectangle {
        id: tip
        property Item target: null
        function show(t) { target = t }
        radius: height / 2
        color: Theme.highContrast ? Theme.surfaceWindow : Qt.rgba(0.024, 0.075, 0.051, 0.86)
        visible: target !== null && ShellState.openPanel === ""
        width: tipLabel.implicitWidth + Theme.space3 * 2
        height: 26
        x: !target ? 0 : dock.vertical ? plate.x + plate.width + Theme.space3 : target.mapToItem(dock, target.width / 2, 0).x - width / 2
        y: !target ? 0 : dock.vertical ? target.mapToItem(dock, 0, target.height / 2).y - height / 2
                                       : plate.y - height - Theme.space3 - (dock.magnify ? dock.iconSize * 0.33 : 0)
        Label { id: tipLabel; anchors.centerIn: parent; text: tip.target ? tip.target.appName : ""; font.pixelSize: Theme.fsSm
                color: Theme.highContrast ? Theme.text : "#FFFFFF" }
    }

    // ---------- Îlots (ADR 0083) ----------
    Surface {
        id: mediaIsland
        kind: Surface.Glass
        elevation: 1
        radius: Theme.radiusXl
        visible: dock.islands && Media.available
        height: dock.plateHeight
        width: mediaRow.implicitWidth + Theme.space3 * 2
        x: Theme.space4
        y: dock.height - height - dock.margin
        transform: Translate { y: dock.hideOffset }
        Row {
            id: mediaRow
            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: Theme.space3 }
            spacing: Theme.space3
            Rectangle {
                width: dock.iconSize * 0.8; height: width; radius: Theme.radiusMd
                color: Theme.accent; clip: true
                anchors.verticalCenter: parent.verticalCenter
                Image { anchors.fill: parent; source: Media.artUrl; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                MouseArea { anchors.fill: parent; onClicked: Media.raise() }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: 170
                spacing: 2
                Label { width: parent.width; elide: Text.ElideRight; text: Media.title || Media.player; font.pixelSize: Theme.fsSm; font.weight: Font.DemiBold
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.raise() } }
                Label { width: parent.width; elide: Text.ElideRight; text: Media.artist || Media.player; font.pixelSize: Theme.fsXs; color: Theme.textSecondary }
                // Progression cliquable (avance dans le morceau).
                Rectangle {
                    visible: Media.length > 0
                    width: parent.width; height: 3; radius: 1.5
                    color: Theme.surfaceActive
                    Rectangle { width: parent.width * Math.min(1, Media.position / Math.max(1, Media.length)); height: parent.height; radius: 1.5; color: Theme.accent }
                    MouseArea { anchors { fill: parent; margins: -5 } cursorShape: Qt.PointingHandCursor; onClicked: (m) => Media.seek(Media.length * m.x / width) }
                }
            }
            IconButton { flat: true; anchors.verticalCenter: parent.verticalCenter; iconName: "skip-back"; enabled: Media.canGoPrevious
                         toolTip: qsTr("Précédent"); onClicked: Media.previous() }
            Rectangle {
                width: 32; height: 32; radius: 16
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; color: Theme.surfaceGroup; width: 16; height: 16 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.playPause() }
                Accessible.role: Accessible.Button
                Accessible.name: Media.playing ? qsTr("Pause") : qsTr("Lecture")
            }
            IconButton { flat: true; anchors.verticalCenter: parent.verticalCenter; iconName: "skip-forward"; enabled: Media.canGoNext
                         toolTip: qsTr("Suivant"); onClicked: Media.next() }
        }
    }
    // Corbeille seule, sans tuile (ADR 0083) : clic = ouvrir, dépôt de fichiers = mettre à la corbeille.
    Item {
        id: placesIsland
        visible: dock.islands
        height: dock.plateHeight
        width: dock.plateHeight
        x: dock.width - width - Theme.space4
        y: dock.height - height - dock.margin
        transform: Translate { y: dock.hideOffset }
        DockItem {
            id: trashItem
            anchors.centerIn: parent
            appId: "user-trash"; appName: qsTr("Corbeille"); base: dock.iconSize; magnify: false; coordItem: dock
            scale: trashDrop.containsDrag ? 1.18 : 1
            Behavior on scale { NumberAnimation { duration: Theme.durFast } }
            onClicked: { ShellState.close(); Session.launch("vinx-files", ["trash:/"]) }
            onHoveredChanged: if (hovered) tip.show(trashItem); else if (tip.target === trashItem) tip.target = null
        }
        DropArea {
            id: trashDrop
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: (drop) => {
                const paths = []
                for (const u of drop.urls) { const t = String(u); if (t.startsWith("file://")) paths.push(decodeURIComponent(t.slice(7))) }
                if (paths.length) { Session.launch("gio", ["trash"].concat(paths)); drop.accept(Qt.MoveAction) }
            }
        }
    }
}
