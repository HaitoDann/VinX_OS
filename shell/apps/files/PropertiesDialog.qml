import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Files

// « Propriétés » (ADR 0059) : type, taille (contenu d'un dossier calculé en direct), emplacement,
// dates, application d'ouverture, lecture seule.
Rectangle {
    id: root
    property url url
    property var model          // FolderModel (formatSize, homeDiskSummary)
    property var p: ({})
    property real folderBytes: -1
    property int folderItems: 0
    property bool counting: false
    property var openWith: ({})
    signal changeApp(string path)
    function show(u) {
        url = u
        p = FileOps.properties(u)
        folderBytes = -1; folderItems = 0; counting = false
        openWith = p.isDir ? ({}) : DefaultApps.defaultFor(p.mime)
        if (p.isDir) { counting = true; FileOps.computeFolderSize(u) }
        visible = true
        forceActiveFocus()
    }
    function date(d) { return d && !isNaN(d) ? Qt.formatDateTime(d, "dd/MM/yyyy 'à' HH:mm") : "—" }
    Connections {
        target: FileOps
        function onFolderSize(u, bytes, items, done) {
            if (u.toString() !== root.url.toString()) return
            root.folderBytes = bytes; root.folderItems = items; root.counting = !done
        }
    }
    visible: false
    anchors.fill: parent
    color: "#66000000"
    z: 200
    MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    Keys.onEscapePressed: visible = false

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
            spacing: Theme.space3
            Row {
                spacing: Theme.space3
                FileTypeIcon { size: 44; fileName: root.p.name || ""; isDir: !!root.p.isDir; mimeType: root.p.mime || "" }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: col.width - 60
                    Label { text: root.p.name || ""; font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideMiddle }
                    Label { text: root.p.isDir ? qsTr("Dossier") : (root.p.mimeDescription || ""); level: Label.Secondary; font.pixelSize: Theme.fsSm }
                }
            }
            Grid {
                columns: 2
                columnSpacing: Theme.space3; rowSpacing: Theme.space2
                width: col.width
                readonly property real keyWidth: 104
                Label { text: root.p.isDir ? qsTr("Contenu") : qsTr("Taille"); level: Label.Secondary; width: parent.keyWidth }
                Label {
                    width: col.width - parent.keyWidth - Theme.space3; wrapMode: Text.WordWrap
                    text: !root.p.isDir ? (root.model ? root.model.formatSize(Number(root.p.size || 0)) : "")
                        : root.folderBytes < 0 ? qsTr("Calcul…")
                        : qsTr("%n élément(s)", "", root.folderItems) + " · " + (root.model ? root.model.formatSize(Number(root.folderBytes)) : "") + (root.counting ? qsTr(" (calcul…)") : "")
                }
                Label { text: qsTr("Emplacement"); level: Label.Secondary; width: parent.keyWidth }
                Row {
                    spacing: Theme.space2
                    Label { text: (root.p.folder || "").replace(/^\/home\/[^/]+/, "~"); width: col.width - 104 - Theme.space3 - 64; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: qsTr("Copier"); color: Theme.accentText; anchors.verticalCenter: parent.verticalCenter
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: FileOps.copyText(root.p.path) } }
                }
                Label { text: qsTr("Modifié"); level: Label.Secondary; width: parent.keyWidth }
                Label { text: root.date(root.p.modified) }
                Label { text: qsTr("Créé"); level: Label.Secondary; width: parent.keyWidth; visible: !isNaN(root.p.created) }
                Label { text: root.date(root.p.created); visible: !isNaN(root.p.created) }
                Label { text: qsTr("Ouvrir avec"); level: Label.Secondary; width: parent.keyWidth; visible: !root.p.isDir }
                Row {
                    visible: !root.p.isDir
                    spacing: Theme.space2
                    Label { text: root.openWith.name || qsTr("Aucune application"); anchors.verticalCenter: parent.verticalCenter }
                    Label { text: qsTr("Changer"); color: Theme.accentText; anchors.verticalCenter: parent.verticalCenter
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.visible = false; root.changeApp(root.p.path) } } }
                }
            }
            Row {
                visible: !root.p.isDir
                spacing: Theme.space2
                Switch {
                    checked: !!root.p.readOnly
                    onToggled: (c) => { if (FileOps.setReadOnly(root.url, c)) root.p = FileOps.properties(root.url) }
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label { text: qsTr("Lecture seule (protéger contre les modifications)"); anchors.verticalCenter: parent.verticalCenter; width: col.width - 60; wrapMode: Text.WordWrap }
            }
            Label { visible: !!root.p.isDir; text: root.model ? root.model.homeDiskSummary() : ""; level: Label.Tertiary; font.pixelSize: Theme.fsSm }
            Row {
                anchors.right: parent.right
                Button { text: qsTr("Fermer"); variant: Button.Secondary; onClicked: root.visible = false }
            }
        }
    }
}
