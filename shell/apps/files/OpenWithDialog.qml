import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Files

// « Ouvrir avec… » (ADR 0059) : applications capables d'ouvrir ce type de fichier, choix retenu si demandé.
Rectangle {
    id: root
    property string path
    property string mime
    property var apps: []
    property int chosen: 0
    property bool remember: false
    function ask(filePath) {
        path = filePath
        mime = DefaultApps.mimeOf(filePath)
        apps = DefaultApps.appsFor(mime)
        chosen = 0; remember = false
        visible = true
        forceActiveFocus()
    }
    function openNow() {
        if (!apps.length) return
        if (remember) DefaultApps.setDefault(mime, apps[chosen].id)
        DefaultApps.openWith(apps[chosen].id, path)
        visible = false
    }
    visible: false
    anchors.fill: parent
    color: "#66000000"
    z: 200
    MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    Keys.onEscapePressed: visible = false
    Keys.onReturnPressed: openNow()

    Surface {
        anchors.centerIn: parent
        width: 400
        height: col.height + Theme.space5 * 2
        radius: Theme.radiusLg
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: Theme.space5; y: Theme.space5
            width: parent.width - Theme.space5 * 2
            spacing: Theme.space2
            Label {
                text: qsTr("Ouvrir « %1 » avec").arg(root.path.split("/").pop())
                font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideMiddle
            }
            Label { visible: root.apps.length === 0; text: qsTr("Aucune application installée ne sait ouvrir ce type de fichier. Le Store peut en proposer."); level: Label.Secondary; wrapMode: Text.WordWrap; width: parent.width }
            Repeater {
                model: root.apps
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: col.width; height: 40; radius: Theme.radiusMd
                    color: root.chosen === index ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : appMouse.containsMouse ? Theme.surfaceHover : "transparent"
                    border.width: root.chosen === index ? 1.5 : 1
                    border.color: root.chosen === index ? Theme.accent : Theme.border
                    Row {
                        anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        Image { source: modelData.icon ? "image://theme/" + modelData.icon : ""; width: 22; height: 22; sourceSize: Qt.size(44, 44); anchors.verticalCenter: parent.verticalCenter }
                        Label { text: modelData.name; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Label { visible: modelData.isDefault; text: qsTr("par défaut"); level: Label.Tertiary; font.pixelSize: Theme.fsSm; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } }
                    MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.chosen = index; onDoubleClicked: { root.chosen = index; root.openNow() } }
                }
            }
            Row {
                visible: root.apps.length > 0
                spacing: Theme.space2
                topPadding: Theme.space1
                Switch { checked: root.remember; onToggled: (c) => root.remember = c; anchors.verticalCenter: parent.verticalCenter }
                Label {
                    text: qsTr("Toujours utiliser pour : %1").arg(DefaultApps.mimeDescription(root.mime) || root.mime)
                    width: col.width - 60; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                }
            }
            Row {
                spacing: Theme.space2
                anchors.right: parent.right
                topPadding: Theme.space2
                Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: root.visible = false }
                Button { text: qsTr("Ouvrir"); variant: Button.Primary; enabled: root.apps.length > 0; onClicked: root.openNow() }
            }
        }
    }
}
