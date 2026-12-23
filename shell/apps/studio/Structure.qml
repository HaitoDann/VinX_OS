import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Arbre du document. Alt+↑ / Alt+↓ déplace, Suppr retire (voir Main.qml).
ListView {
    id: root
    required property var project
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    // La sélection reste visible, d'où qu'elle vienne.
    function reveal() { const i = model.findIndex(m => m.path.join() === project.path.join() && m.path.length === project.path.length); if (i >= 0) positionViewAtIndex(i, ListView.Contain) }
    onModelChanged: Qt.callLater(reveal)
    Connections { target: root.project; function onPathChanged() { Qt.callLater(root.reveal) } }
    model: {
        const out = []
        const walk = (n, path) => {
            const def = Kit.find(n.type)
            const own = ["title", "text", "toolTip", "key"].map(k => Doc.get(n, k)).find(v => v !== undefined)
            out.push({ path: path, icon: def ? def.icon : "terminal", name: def ? def.name : n.type, detail: own ? Doc.textOf(own) || "" : "" })
            Doc.children(n).forEach((c, i) => walk(c, path.concat([i])))
        }
        if (project.doc) walk(project.doc.root, [])
        return out
    }
    delegate: Rectangle {
        required property var modelData
        readonly property bool on: root.project.path.join() === modelData.path.join() && root.project.path.length === modelData.path.length
        width: ListView.view.width; height: 26
        radius: Theme.radiusSm
        color: on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : mouse.containsMouse ? Theme.surfaceHover : "transparent"
        Accessible.role: Accessible.TreeItem; Accessible.name: modelData.name + " " + modelData.detail; Accessible.selected: on
        Icon { id: icon; x: Theme.space2 + modelData.path.length * 14; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; name: modelData.icon; color: Theme.textSecondary }
        Label {
            anchors { left: icon.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
            text: modelData.detail || modelData.name
            font.pixelSize: Theme.fsSm; font.weight: parent.on ? Font.DemiBold : Font.Normal
        }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.project.path = parent.modelData.path; root.forceActiveFocus() } }
    }
}
