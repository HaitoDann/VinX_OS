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
    // ---------- Modules (ADR 0084) ----------
    // Liste ordonnée (Paramètres → Dock) : launcher, apps, media, clock, status, downloads, trash, separator.
    // Sans réglage : reprise de l'ancien interrupteur « îlots » (ADR 0083).
    readonly property var knownModules: ["launcher", "apps", "media", "clock", "status", "downloads", "trash", "separator"]
    readonly property bool legacyIslands: { rev; const v = Preferences.value("dock/islands", true); return v === true || v === "true" }
    readonly property var modules: {
        rev
        // Liste QSettings (QStringList) ou texte « a,b,c » : on normalise en tableau de noms connus, sans doublon.
        let raw = Preferences.value("dock/modules", "")
        if (raw === undefined || raw === null || raw === "") raw = legacyIslands ? ["media", "apps", "trash"] : ["apps"]
        else if (!Array.isArray(raw)) raw = String(raw).split(",")
        const out = []
        for (const k of raw) { const t = String(k).trim(); if (knownModules.indexOf(t) >= 0 && out.indexOf(t) < 0) out.push(t) }
        return out
    }
    // Disposition : « compact » (un plateau), « islands » (un plateau par module), « spread » (applications au centre,
    // les autres modules aux bords de l'écran : l'ancien mode îlots) ou « stretched » (barre sur toute la largeur).
    readonly property string layout: {
        rev
        const s = String(Preferences.value("dock/layout", ""))
        if (["compact", "islands", "spread", "stretched"].indexOf(s) >= 0) return s
        return legacyIslands ? "spread" : "compact"
    }
    readonly property var shownModules: modules.filter(k => k !== "media" || Media.available)
    // Plateaux à gauche, au centre et à droite ; chaque plateau est une liste de modules.
    readonly property var groups: {
        const m = shownModules, a = m.indexOf("apps")
        const each = l => l.filter(k => k !== "separator").map(k => [k])
        if (vertical || layout === "compact" || (a < 0 && layout !== "islands"))
            return { left: [], center: m.length ? [m] : [], right: [] }
        if (layout === "islands") return { left: [], center: each(m), right: [] }
        const before = m.slice(0, a), after = m.slice(a + 1)
        if (layout === "stretched")
            return { left: before.length ? [before] : [], center: [["apps"]], right: after.length ? [after] : [] }
        return { left: each(before), center: [["apps"]], right: each(after) }
    }
    readonly property bool stretched: !vertical && layout === "stretched" && shownModules.indexOf("apps") >= 0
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
        ? (vertical ? Qt.rect(0, centerRow.y, centerRow.x + centerRow.width, centerRow.height)
           : stretched ? Qt.rect(0, bar.y, width, height - bar.y)
                       : Qt.rect(centerRow.x, centerRow.y, centerRow.width, height - centerRow.y))
        : vertical ? Qt.rect(0, 0, 4, height) : Qt.rect(0, height - 4, width, 4)
    // Zones qui reçoivent le pointeur : le plateau central et les plateaux des bords.
    // Liste plate [x, y, w, h, ...] : un tableau de rect JS n'arrive pas en QRectF côté C++.
    readonly property var inputRects: {
        const r = [inputRect.x, inputRect.y, inputRect.width, inputRect.height]
        if (shown && !vertical && !stretched) {
            if (leftRow.width > 0) r.push(leftRow.x, leftRow.y, leftRow.width, height - leftRow.y)
            if (rightRow.width > 0) r.push(rightRow.x, rightRow.y, rightRow.width, height - rightRow.y)
        }
        return r
    }
    readonly property string downloadsPath: {
        const d = Session.capture("xdg-user-dir", ["DOWNLOAD"]).trim()
        return d !== "" ? d : Session.environment("HOME") + "/Downloads"
    }

    // Icône d'application à la position i (tests, aperçu).
    property Item appsRep: null
    function itemAt(i) { const c = appsRep ? appsRep.itemAt(i) : null; return c ? c.children[1] : null }
    // Personnaliser (clic droit sur le fond du dock) : Paramètres → Dock.
    function customize() { ShellState.close(); Session.launch("vinx-settings", ["--page", "dock"]) }

    function rectOf(it) {
        const p = it.mapToItem(null, 0, 0)
        return Qt.rect(p.x + screenOffset.x, p.y + screenOffset.y, it.width, it.height)
    }

    // Concentration (ADR 0072) : dock atténué tant que le pointeur ne s'en approche pas.
    opacity: ShellState.focusing && !dockHover.hovered ? 0.45 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
    HoverHandler { id: dockHover }

    // Barre étirée : un seul plateau sur toute la largeur, collé au bas de l'écran.
    Surface {
        id: bar
        visible: dock.stretched
        kind: Surface.Glass
        elevation: 1
        radius: 0
        width: dock.width
        height: dock.plateHeight + dock.margin
        y: dock.height - height
        transform: Translate { y: dock.hideOffset }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: dock.customize() }
    }

    // Position du pointeur dans le dock (coordonnées du Dock), pour l'agrandissement.
    HoverHandler { id: hover }

    Grid {
        id: leftRow
        visible: !dock.vertical
        spacing: Theme.space3
        rows: 1
        verticalItemAlignment: Grid.AlignBottom
        x: dock.stretched ? Theme.space3 : Theme.space4
        y: dock.height - dock.plateHeight - (dock.stretched ? 0 : dock.margin)
        transform: Translate { y: dock.hideOffset }
        Repeater { model: dock.groups.left; delegate: groupC }
    }
    Grid {
        id: centerRow
        spacing: Theme.space3
        columns: dock.vertical ? 1 : -1
        rows: dock.vertical ? -1 : 1
        verticalItemAlignment: Grid.AlignBottom
        horizontalItemAlignment: Grid.AlignHCenter
        x: dock.vertical ? dock.margin : (dock.width - width) / 2
        y: dock.vertical ? (dock.height - height) / 2 : dock.height - height - (dock.stretched ? 0 : dock.margin)
        transform: Translate { x: dock.vertical ? -dock.hideOffset : 0; y: dock.vertical ? 0 : dock.hideOffset }
        Repeater { model: dock.groups.center; delegate: groupC }
    }
    Grid {
        id: rightRow
        visible: !dock.vertical
        spacing: Theme.space3
        rows: 1
        verticalItemAlignment: Grid.AlignBottom
        x: dock.width - width - (dock.stretched ? Theme.space3 : Theme.space4)
        y: dock.height - dock.plateHeight - (dock.stretched ? 0 : dock.margin)
        transform: Translate { y: dock.hideOffset }
        Repeater { model: dock.groups.right; delegate: groupC }
    }

    // Un plateau : fond en verre (sauf barre étirée et place seule en mode « spread ») et ses modules.
    Component {
        id: groupC
        Item {
            id: grp
            required property var modelData
            readonly property bool bare: dock.stretched
                || (dock.layout === "spread" && modelData.length === 1 && (modelData[0] === "trash" || modelData[0] === "downloads"))
            width: dock.vertical ? dock.plateHeight : content.width + Theme.space3 * 2
            height: dock.vertical ? content.height + Theme.space3 * 2 : dock.plateHeight
            Surface {
                anchors.fill: parent
                visible: !grp.bare
                kind: Surface.Glass
                elevation: 1
                radius: Theme.radiusXl
                // Verre (ADR 0076) : filet clair intérieur qui détache le plateau du fond.
                Rectangle {
                    anchors { fill: parent; margins: 1 }
                    radius: parent.radius - 1
                    color: "transparent"
                    visible: Theme.glass && !Theme.highContrast
                    border.width: 1
                    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.70)
                }
            }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: dock.customize() }
            Grid {
                id: content
                spacing: Theme.space2
                columns: dock.vertical ? 1 : -1
                rows: dock.vertical ? -1 : 1
                verticalItemAlignment: Grid.AlignBottom
                horizontalItemAlignment: Grid.AlignHCenter
                x: (grp.width - width) / 2
                y: dock.vertical ? Theme.space3 : grp.height - height - Theme.space2 - 2
                Repeater {
                    model: grp.modelData
                    delegate: Loader {
                        required property string modelData
                        readonly property string kindName: modelData
                        sourceComponent: modelData === "apps" ? appsC : moduleC
                    }
                }
            }
        }
    }

    Component {
        id: moduleC
        DockModule {
            id: m
            kind: parent ? parent.kindName : ""
            host: dock
            onHoveredChanged: if (hovered && kind !== "separator" && kind !== "media") tip.show(m); else if (tip.target === m) tip.target = null
        }
    }

    // Applications épinglées | séparateur | applications ouvertes non épinglées.
    Component {
        id: appsC
        Grid {
            id: row
            spacing: Theme.space2
            columns: dock.vertical ? 1 : -1
            rows: dock.vertical ? -1 : 1
            verticalItemAlignment: Grid.AlignBottom
            horizontalItemAlignment: Grid.AlignHCenter
            Component.onCompleted: dock.appsRep = rep
            Component.onDestruction: if (dock.appsRep === rep) dock.appsRep = null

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
        x: !target ? 0 : dock.vertical ? centerRow.x + centerRow.width + Theme.space3 : target.mapToItem(dock, target.width / 2, 0).x - width / 2
        y: !target ? 0 : dock.vertical ? target.mapToItem(dock, 0, target.height / 2).y - height / 2
                                       : dock.height - dock.plateHeight - dock.margin - height - Theme.space3 - (dock.magnify ? dock.iconSize * 0.33 : 0)
        Label { id: tipLabel; anchors.centerIn: parent; text: tip.target ? tip.target.appName : ""; font.pixelSize: Theme.fsSm
                color: Theme.highContrast ? Theme.text : "#FFFFFF" }
    }
}
