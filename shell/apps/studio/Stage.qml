import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Aperçu réel : le QML du document est chargé tel quel par Qt, dans une fausse fenêtre de Paramètres
// ou sur un fond de bureau. En mode « Dessiner », un calque reçoit la souris : choisir, déplacer, déposer.
Item {
    id: stage
    required property var project
    property bool editing: true
    property string buildError: ""
    property Item content: null
    property int revision: 0                 // géométrie à relire
    property var drop: null                  // { parent, index, line, slot } pendant un glisser
    readonly property bool widget: project.kind === "widget"
    signal activated()

    // ---------- Construction ----------
    readonly property string source: project.doc ? Kit.preview(project.doc, project.codeAllowed, editing) : ""
    onSourceChanged: rebuild()
    Component.onCompleted: rebuild()
    function rebuild() {
        if (source === "") return
        let item = null
        try {
            item = Qt.createQmlObject(source, host, Qt.resolvedUrl("apercu.qml"))   // à côté de StudioWidget, StudioCode…
        } catch (e) {
            buildError = e.qmlErrors && e.qmlErrors.length ? e.qmlErrors[0].message : String(e)
            return
        }
        const old = content
        content = item
        if (old) { old.visible = false; old.destroy() }
        buildError = ""
        settle.restart()
        refresh()
    }
    function refresh() { ++revision }
    // Colonnes et rangées placent leurs enfants à l'image suivante ; les animations durent ≤ 200 ms.
    Timer { id: settle; property int n: 0; interval: 30; repeat: true; onRunningChanged: n = 0; onTriggered: { stage.refresh(); if (++n > 9) stop() } }
    onWidthChanged: settle.restart()
    onHeightChanged: settle.restart()

    function itemAt(path) {
        const name = "studio:" + path.join(".")
        const find = it => {
            if (it.objectName === name) return it
            for (let i = 0; i < it.children.length; ++i) { const r = find(it.children[i]); if (r) return r }   // « children » ne se parcourt pas avec for…of en Qt 6.4
            return null
        }
        return content ? find(content) : null
    }
    function rectOf(path) {
        revision
        const it = itemAt(path)
        if (!it || !it.visible) return Qt.rect(0, 0, 0, 0)
        // La marge entre deux groupes fait partie d'une ligne de réglage : elle n'est pas encadrée.
        return it.mapToItem(overlay, 0, 0, it.width, it.height - (it.settingsRow === true ? it.gap : 0))
    }
    function contains(r, x, y) { return r.width > 0 && x >= r.x && y >= r.y && x <= r.x + r.width && y <= r.y + r.height }
    // Nœud le plus profond sous le pointeur ; [] (la racine) à défaut.
    function pick(x, y) {
        let best = []
        const walk = (node, path) => Doc.children(node).forEach((c, i) => {
            const p = path.concat([i])
            if (contains(rectOf(p), x, y)) best = p
            walk(c, p)
        })
        walk(project.doc.root, [])
        return best
    }

    // ---------- Déposer ----------
    // Emplacement visé par un composant « type » au point (x, y) ; moving : chemin du nœud déplacé, ou null.
    function target(type, moving, x, y) {
        const doc = project.doc
        let best = null
        const can = (node, path) => {
            // Un emplacement unique occupé par le composant déplacé lui-même est libre.
            if (moving && moving.length && moving.slice(0, -1).join() === path.join()) return true
            return Kit.accepts(node, type)
        }
        const walk = (node, path) => {
            if (moving && Doc.isInside(path, moving)) return
            if ((path.length === 0 || contains(rectOf(path), x, y)) && can(node, path)) best = path
            Doc.children(node).forEach((c, i) => walk(c, path.concat([i])))
        }
        walk(doc.root, [])
        if (!best) {
            const at = Kit.placeFor(doc, [], type)
            if (!at) return null
            best = at.parent
        }
        const node = Doc.nodeAt(doc, best), kids = Doc.children(node), box = rectOf(best)
        const flow = Kit.find(node.type).flow
        if (flow === "slot") return { parent: best, index: 0, slot: true, line: box }
        const row = flow === "row", rects = kids.map((c, i) => rectOf(best.concat([i])))
        let index = 0
        rects.forEach((r, i) => { if (row ? x > r.x + r.width / 2 : y > r.y + r.height / 2) index = i + 1 })
        const prev = rects[index - 1], next = rects[index]
        const edge = r => row ? r.x : r.y, end = r => row ? r.x + r.width : r.y + r.height
        const at = prev && next ? (end(prev) + edge(next)) / 2 : prev ? end(prev) + 2 : next ? edge(next) - 2 : edge(box) + 2
        return { parent: best, index: index, slot: false,
                 line: row ? Qt.rect(at - 1.5, box.y, 3, Math.max(20, box.height)) : Qt.rect(box.x, at - 1.5, Math.max(40, box.width), 3) }
    }
    // Glisser depuis la palette : coordonnées de la scène.
    function dragOver(type, sceneX, sceneY) {
        const p = overlay.mapFromItem(null, sceneX, sceneY), s = stage.mapFromItem(null, sceneX, sceneY)
        drop = editing && !project.error && project.doc && contains(Qt.rect(0, 0, width, height), s.x, s.y) ? target(type, null, p.x, p.y) : null
    }
    function dropNew(type) {
        const d = drop
        drop = null
        if (d) project.add(type, d.parent, d.index)
    }

    // ---------- Décor ----------
    Loader {
        anchors.fill: parent
        active: stage.widget
        sourceComponent: LogoWallpaper {}
    }
    Rectangle { anchors.fill: parent; visible: !stage.widget; color: Theme.background }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, frame.y + frame.height + Theme.space5)
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Rectangle {
            id: frame
            readonly property int margin: stage.widget ? 0 : Theme.space5
            width: stage.widget ? host.width : Math.min(700, flick.width - Theme.space5 * 2)
            height: host.height + margin * 2
            x: Math.round((flick.width - width) / 2); y: Theme.space5
            radius: stage.widget ? 0 : 12
            color: stage.widget ? "transparent" : Theme.surfaceWindow
            border.width: stage.widget ? 0 : 1; border.color: Theme.border
            Item {
                id: host
                x: frame.margin; y: frame.margin
                width: stage.widget ? (stage.content ? stage.content.width : 260) : frame.width - frame.margin * 2
                height: stage.content ? Math.max(60, stage.content.height) : 60
                onHeightChanged: settle.restart()
            }
        }

        Item {
            id: overlay
            objectName: "studioOverlay"
            width: flick.contentWidth; height: flick.contentHeight
            visible: stage.editing
            property var hovered: null

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: stage.editing && !!stage.project.doc
                property var pressedPath: null
                property point origin
                property bool dragging: false
                preventStealing: true
                onPressed: (m) => {
                    stage.activated()
                    pressedPath = stage.pick(m.x, m.y); origin = Qt.point(m.x, m.y); dragging = false
                    stage.project.path = pressedPath
                }
                onPositionChanged: (m) => {
                    if (!pressed) { overlay.hovered = stage.pick(m.x, m.y); return }
                    if (!pressedPath || !pressedPath.length || stage.project.error) return
                    if (!dragging && Math.abs(m.x - origin.x) + Math.abs(m.y - origin.y) > 8) dragging = true
                    if (dragging) stage.drop = stage.target(stage.project.node.type, pressedPath, m.x, m.y)
                }
                onReleased: {
                    const d = stage.drop
                    stage.drop = null
                    if (dragging && d) stage.project.move(pressedPath, d.parent, d.index)
                    dragging = false; pressedPath = null
                }
                onCanceled: { stage.drop = null; dragging = false; pressedPath = null }
                onExited: overlay.hovered = null
                cursorShape: dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
            }

            component Frame: Rectangle {
                property rect box
                x: box.x - 2; y: box.y - 2; width: box.width + 4; height: box.height + 4
                visible: box.width > 0
                radius: Theme.radiusXs
                color: "transparent"
                border.color: Theme.accentForeground
            }
            Frame { box: overlay.hovered ? stage.rectOf(overlay.hovered) : Qt.rect(0, 0, 0, 0); border.width: 1; opacity: 0.5 }
            Frame {
                id: selection
                box: stage.project.doc ? stage.rectOf(stage.project.path) : Qt.rect(0, 0, 0, 0)
                border.width: 2
                Rectangle {
                    x: parent.width - width; y: parent.y > height ? -height - 1 : parent.height + 1   // à droite : les titres sont à gauche
                    width: tag.implicitWidth + 12; height: 18; radius: Theme.radiusXs
                    color: Theme.accent
                    Label {
                        id: tag
                        anchors.centerIn: parent
                        readonly property var def: stage.project.node ? Kit.find(stage.project.node.type) : null
                        text: def ? def.name : stage.project.node ? stage.project.node.type : ""
                        color: Theme.accentText; font.pixelSize: Theme.fsXs; font.weight: Font.Medium
                    }
                }
            }
            // Repère de dépôt.
            Rectangle {
                visible: !!stage.drop
                readonly property rect box: stage.drop ? stage.drop.line : Qt.rect(0, 0, 0, 0)
                readonly property bool slot: !!stage.drop && stage.drop.slot
                x: box.x; y: box.y; width: box.width; height: box.height
                radius: slot ? Theme.radiusLg : 1.5
                color: slot ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.accent
                border.width: 1; border.color: Theme.accentForeground
            }
        }
    }
}
