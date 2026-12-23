import QtQuick
import Vinx.Theme

// Panneau flottant ancré sur un élément (menus, centre de contrôle, calendrier).
// À placer dans une couche qui recouvre la fenêtre : il remplit son parent,
// intercepte le clic extérieur (fermeture) et se positionne sous / sur l'ancre.
Item {
    id: root
    enum Edge { Below, Above }
    enum Align { Start, Center, End }

    property bool open: false
    property Item anchorItem
    // Zone d'ancrage en coordonnées du popover, si l'ancre est dans une autre fenêtre (shell).
    property rect anchorRect
    property int edge: Popover.Below
    property int align: Popover.Start
    property int padding: Theme.space1
    property bool closeOnOutsideClick: true
    property bool opaque: false              // voir Surface.opaque
    // Ouverture depuis le point d'attache (centre de contrôle, ADR 0075) : le panneau grandit
    // légèrement depuis l'icône (200 ms, petit rebond) au lieu de glisser.
    property bool unfold: false
    property real anchorCenterX: 0
    default property alias content: body.data
    signal closed()

    function show(item) {
        if (item) anchorItem = item
        reposition()
        Qt.callLater(reposition)   // la taille du contenu peut n'être connue qu'après une passe
        open = true
        forceActiveFocus()
    }
    function close() { if (open) { open = false; closed() } }
    function toggle(item) { open ? close() : show(item) }

    // Effet verre (ADR 0061) : la fenêtre des panneaux floute la zone du panneau ouvert.
    function publishBlur() {
        const w = root.Window.window
        if (!w || w.blurRect === undefined) return
        // Position finale du panneau (sans le décalage de l'animation d'entrée), sinon la zone
        // floutée reste décalée de 10 px et laisse une bande nette en bas et à gauche.
        if (open) { const p = root.mapToItem(null, panel.x, panel.y); w.blurRect = Qt.rect(p.x, p.y, panel.width, panel.height) }
        else if (w.blurOwner === root) w.blurRect = Qt.rect(0, 0, 0, 0)
        if (open) w.blurOwner = root
    }
    onOpenChanged: publishBlur()

    function reposition() {
        let a
        if (anchorItem) {
            const p = anchorItem.mapToItem(root, 0, 0)
            a = Qt.rect(p.x, p.y, anchorItem.width, anchorItem.height)
        } else if (anchorRect.width > 0) {
            a = anchorRect
        } else return
        let x = align === Popover.End ? a.x + a.width - panel.width
              : align === Popover.Center ? a.x + (a.width - panel.width) / 2 : a.x
        panel.x = Math.max(8, Math.min(x, width - panel.width - 8))
        let y = edge === Popover.Above ? a.y - panel.height - 6 : a.y + a.height + 6
        // Pas la place en dessous (menu contextuel près du bas de la fenêtre) : ouvrir au-dessus ;
        // et inversement. En dernier recours, rester entièrement dans la fenêtre.
        if (edge !== Popover.Above && y + panel.height > height - 8 && a.y - panel.height - 6 >= 8)
            y = a.y - panel.height - 6
        else if (edge === Popover.Above && y < 8 && a.y + a.height + 6 + panel.height <= height - 8)
            y = a.y + a.height + 6
        panel.y = Math.max(8, Math.min(y, height - panel.height - 8))
        anchorCenterX = a.x + a.width / 2 - panel.x
        publishBlur()
    }

    anchors.fill: parent
    z: 1000
    onWidthChanged: if (open) reposition()
    onHeightChanged: if (open) reposition()
    visible: panel.opacity > 0
    Keys.onEscapePressed: close()

    MouseArea {
        anchors.fill: parent
        enabled: root.open && root.closeOnOutsideClick
        onPressed: root.close()
    }

    Surface {
        id: panel
        kind: Surface.Strong
        opaque: root.opaque
        elevation: 2
        width: body.childrenRect.width + root.padding * 2
        height: body.childrenRect.height + root.padding * 2
        onWidthChanged: root.reposition()
        onHeightChanged: root.reposition()

        // Mouvement (ADR 0071) : le panneau glisse de 8 px depuis son point d'attache en fondu,
        // 150 ms sur une courbe de décélération ; jamais plus de 200 ms.
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.reduceMotion ? 0 : (root.unfold && !root.open ? 140 : 150); easing.type: Easing.OutCubic } }
        transform: [
            Translate {
                x: 0
                y: root.unfold || root.open ? 0 : (root.edge === Popover.Above ? 8 : -8)
                Behavior on y { NumberAnimation { duration: Theme.reduceMotion ? 0 : 150; easing.type: Easing.OutCubic } }
            },
            Scale {
                origin.x: root.anchorCenterX; origin.y: -14
                xScale: root.unfold && !root.open && !Theme.reduceMotion ? 0.92 : 1
                yScale: xScale
                Behavior on xScale {
                    NumberAnimation { duration: Theme.reduceMotion ? 0 : (root.open ? 200 : 140)
                                      easing.type: root.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.4 }
                }
            }
        ]
        edgeProgress: root.open ? 1 : 0
        Behavior on edgeProgress { NumberAnimation { duration: Theme.durSlow; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }   // les clics dans le panneau ne le ferment pas
        Item {
            id: body
            x: root.padding; y: root.padding
            width: childrenRect.width; height: childrenRect.height
        }
    }
}
