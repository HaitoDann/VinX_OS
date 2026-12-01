import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Files

// Aperçu rapide (Espace, ADR 0060) : images, PDF, texte ; les autres types montrent leur icône.
// Flèches : fichier précédent/suivant ; Espace ou Échap : fermer ; Entrée : ouvrir.
Rectangle {
    id: root
    property var model                  // FolderModel
    property int index: -1
    readonly property var entry: index >= 0 && model ? model.get(index) : null
    readonly property string path: entry ? entry.path : ""
    readonly property string mime: entry ? DefaultApps.mimeOf(path) : ""
    readonly property string kind: !entry ? "" : mime.startsWith("image/") ? "image"
                                 : mime === "application/pdf" ? "pdf"
                                 : (mime.startsWith("text/") || /json|xml|javascript|x-shellscript|x-yaml|toml|csv/.test(mime)) ? "text" : "other"
    readonly property int pages: kind === "pdf" ? FileOps.pdfPages(path) : 0
    property int page: 0
    readonly property string text: kind === "text" ? FileOps.previewText(path) : ""
    readonly property var app: entry ? DefaultApps.defaultFor(mime) : ({})
    signal moved(int index)

    function show(i) { index = i; page = 0; visible = true; forceActiveFocus() }
    function step(d) {
        let i = index
        do { i += d } while (i >= 0 && i < model.count && model.get(i).isDir)
        if (i >= 0 && i < model.count) { index = i; page = 0; moved(i) }
    }
    function openNow() { if (entry) FileOps.open(entry.url); visible = false }

    visible: false
    anchors.fill: parent
    color: "#99000000"
    z: 210
    MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    Keys.onPressed: (ev) => {
        if (ev.key === Qt.Key_Escape || ev.key === Qt.Key_Space) root.visible = false
        else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) root.step(1)
        else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) root.step(-1)
        else if (ev.key === Qt.Key_PageDown && root.page < root.pages - 1) root.page++
        else if (ev.key === Qt.Key_PageUp && root.page > 0) root.page--
        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) root.openNow()
        else return
        ev.accepted = true
    }

    Surface {
        id: box
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 900)
        height: Math.min(parent.height - 60, 700)
        radius: Theme.radiusLg
        clip: true
        MouseArea { anchors.fill: parent }

        Item {
            id: head
            width: parent.width; height: 52
            Column {
                anchors { left: parent.left; leftMargin: Theme.space4; right: actions.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                Label { text: root.entry ? root.entry.name : ""; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideMiddle }
                Label {
                    width: parent.width; elide: Text.ElideRight
                    text: !root.entry ? "" : (root.pages > 0 ? qsTr("Page %1 / %2").arg(root.page + 1).arg(root.pages) + " · " : "")
                                              + (root.model ? root.model.formatSize(Number(root.entry.size || 0)) : "")
                    level: Label.Secondary; font.pixelSize: Theme.fsSm
                }
            }
            Row {
                id: actions
                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                Button {
                    text: root.app && root.app.name ? qsTr("Ouvrir avec %1").arg(root.app.name) : qsTr("Ouvrir")
                    variant: Button.Primary
                    onClicked: root.openNow()
                }
                IconButton { iconName: "close"; flat: true; toolTip: qsTr("Fermer (Espace)"); onClicked: root.visible = false }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }
        }

        Rectangle {
            anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            color: Theme.surfaceSunken

            Image {
                visible: root.kind === "image" || root.kind === "pdf"
                anchors { fill: parent; margins: Theme.space4 }
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                sourceSize.height: height * 2
                source: !root.visible ? "" : root.kind === "image" ? root.entry.url
                      : root.kind === "pdf" ? "image://quicklook/" + encodeURIComponent(root.path) + "?page=" + root.page : ""
            }
            Flickable {
                visible: root.kind === "text"
                anchors { fill: parent; margins: Theme.space4 }
                contentHeight: textView.height
                clip: true
                TextEdit {
                    id: textView
                    width: parent.width
                    text: root.text
                    readOnly: true; selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    font.family: "monospace"; font.pixelSize: Theme.fsSm
                    color: Theme.text
                }
            }
            Column {
                visible: root.kind === "other" || (root.kind === "text" && root.text === "")
                anchors.centerIn: parent
                spacing: Theme.space3
                FileIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 96; height: 96; size: 96; name: root.entry ? root.entry.name : ""; isDir: false; mimeType: root.mime; iconName: root.entry ? root.entry.iconName || "" : "" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: DefaultApps.mimeDescription(root.mime) || root.mime; level: Label.Secondary }
            }
            // Pages du PDF.
            Row {
                visible: root.pages > 1
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space3 }
                spacing: Theme.space2
                IconButton { iconName: "chevron-l"; enabled: root.page > 0; toolTip: qsTr("Page précédente"); onClicked: root.page-- }
                IconButton { iconName: "chevron-r"; enabled: root.page < root.pages - 1; toolTip: qsTr("Page suivante"); onClicked: root.page++ }
            }
        }
    }
}
