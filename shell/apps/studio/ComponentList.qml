import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Composants à glisser sur l'écran ; double-clic ou Entrée : ajouter à la sélection.
Flickable {
    id: root
    property bool available: true
    signal dragMoved(var component, real sceneX, real sceneY)
    signal dropped(var component)
    signal canceled()
    signal chosen(var component)
    contentHeight: column.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    opacity: available ? 1 : 0.45

    readonly property var groups: {
        const out = []
        Kit.components.forEach(c => { let g = out.find(x => x.name === c.group); if (!g) out.push(g = { name: c.group, items: [] }); g.items.push(c) })
        return out
    }
    Column {
        id: column
        width: root.width
        Repeater {
            model: root.groups
            Column {
                id: group
                required property var modelData
                width: column.width
                Label { text: group.modelData.name; level: Label.Tertiary; font.pixelSize: Theme.fsXs; height: 26; leftPadding: Theme.space2; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
                Repeater {
                    model: group.modelData.items
                    Rectangle {
                        id: entry
                        required property var modelData
                        objectName: "palette:" + modelData.type
                        width: column.width; height: 28
                        radius: Theme.radiusSm
                        color: mouse.pressed ? Theme.surfaceActive : mouse.containsMouse ? Theme.surfaceHover : "transparent"
                        border.width: activeFocus ? 2 : 0; border.color: Theme.accentForeground
                        activeFocusOnTab: true
                        enabled: root.available
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Ajouter : %1").arg(modelData.name)
                        Keys.onReturnPressed: root.chosen(modelData)
                        Keys.onSpacePressed: root.chosen(modelData)
                        Row {
                            anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                            spacing: Theme.space2
                            Icon { name: entry.modelData.icon; width: 16; height: 16; color: Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                            Label { text: entry.modelData.name }
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property point origin
                            property bool dragging: false
                            onPressed: (m) => { origin = Qt.point(m.x, m.y); dragging = false }
                            onPositionChanged: (m) => {
                                if (!pressed) return
                                if (Math.abs(m.x - origin.x) + Math.abs(m.y - origin.y) > 8) dragging = true
                                if (dragging) { const p = mapToItem(null, m.x, m.y); root.dragMoved(entry.modelData, p.x, p.y) }
                            }
                            onReleased: { if (dragging) root.dropped(entry.modelData); dragging = false }
                            onCanceled: { root.canceled(); dragging = false }
                            onDoubleClicked: root.chosen(entry.modelData)
                        }
                    }
                }
            }
        }
    }
}
