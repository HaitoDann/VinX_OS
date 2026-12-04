import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Files

// Renommer plusieurs fichiers (ADR 0067) : Numéroter, Remplacer, Ajouter ; aperçu avant / après.
// Rien ne change avant « Renommer » ; Ctrl+Z dans Fichiers annule le dernier renommage.
Rectangle {
    id: root
    property var urls: []
    property var before: []
    readonly property var modes: ["number", "replace", "add"]
    readonly property var after: visible ? FileOps.renamePreview(urls, {
        mode: modes[modeSeg.currentIndex], a: fieldA.input.text, b: fieldB.input.text,
        digits: numSeg.currentIndex === 1 ? 0 : 3, useDate: numSeg.currentIndex === 2 }) : []
    readonly property int changes: after.filter((n, i) => n !== before[i]).length
    function ask(urls, names) {
        root.urls = urls; root.before = names
        fieldA.input.text = ""; fieldB.input.text = ""
        visible = true
        fieldA.input.forceActiveFocus()
    }
    function run() {
        if (!changes) return
        visible = false
        FileOps.renameMany(urls, after)
    }

    visible: false
    anchors.fill: parent
    color: "#66000000"
    z: 200
    MouseArea { anchors.fill: parent }
    Keys.onEscapePressed: visible = false

    component Field: Rectangle {
        property alias input: inp
        property string placeholder
        width: 240; height: 32; radius: Theme.radiusMd
        color: Theme.surfaceWindow
        border.width: inp.activeFocus ? 2 : 1
        border.color: inp.activeFocus ? Theme.accent : Theme.border
        TextInput {
            id: inp
            anchors { left: parent.left; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
            color: Theme.text; selectByMouse: true; clip: true
            onAccepted: root.run()
            Keys.onEscapePressed: root.visible = false
        }
        Label { visible: inp.text === ""; text: parent.placeholder; level: Label.Tertiary; anchors { left: inp.left; verticalCenter: parent.verticalCenter } }
    }

    Surface {
        anchors.centerIn: parent
        width: Math.min(560, root.width - 40)
        height: col.height + Theme.space5 * 2
        radius: Theme.radiusLg
        Column {
            id: col
            x: Theme.space5; y: Theme.space5
            width: parent.width - Theme.space5 * 2
            spacing: Theme.space3
            Label { text: qsTr("Renommer %n fichier(s)", "", root.urls.length); font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold }
            SegmentedControl { id: modeSeg; model: [qsTr("Numéroter"), qsTr("Remplacer"), qsTr("Ajouter")] }
            ListRow {
                width: parent.width
                title: [qsTr("Nom"), qsTr("Rechercher"), qsTr("Avant le nom")][modeSeg.currentIndex]
                Field { id: fieldA; placeholder: [qsTr("ex. Vacances Bretagne"), qsTr("Mot à remplacer"), qsTr("ex. 2026 - ")][modeSeg.currentIndex] }
            }
            ListRow {
                visible: modeSeg.currentIndex > 0
                width: parent.width
                title: modeSeg.currentIndex === 1 ? qsTr("Remplacer par") : qsTr("Après le nom")
                Field { id: fieldB; placeholder: modeSeg.currentIndex === 1 ? qsTr("Nouveau mot (vide : supprimer)") : qsTr("ex.  - copie") }
            }
            ListRow {
                visible: modeSeg.currentIndex === 0
                width: parent.width
                title: qsTr("Numéros")
                SegmentedControl { id: numSeg; model: ["001", "1", qsTr("Date de la photo")] }
            }
            Label { text: qsTr("Aperçu"); level: Label.Secondary; font.pixelSize: Theme.fsXs }
            Rectangle {
                width: parent.width
                height: Math.min(list.contentHeight, 200) + Theme.space2 * 2
                radius: Theme.radiusMd
                color: Theme.surfaceGroup
                ListView {
                    id: list
                    anchors { fill: parent; margins: Theme.space2 }
                    clip: true
                    model: root.after
                    delegate: Row {
                        required property int index
                        required property string modelData
                        width: list.width; height: 26
                        spacing: Theme.space2
                        Label { width: (parent.width - 30) / 2; text: root.before[index] || ""; level: Label.Secondary; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter }
                        Label { width: 14; text: "→"; level: Label.Tertiary; anchors.verticalCenter: parent.verticalCenter }
                        Label { width: (parent.width - 30) / 2; text: modelData; font.weight: modelData !== root.before[index] ? Font.DemiBold : Font.Normal; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
            Item {
                width: parent.width; height: 36
                Label { text: qsTr("Ctrl+Z annule ensuite le renommage."); level: Label.Tertiary; font.pixelSize: Theme.fsSm; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.right: parent.right
                    spacing: Theme.space2
                    Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: root.visible = false }
                    Button { text: qsTr("Renommer"); variant: Button.Primary; enabled: root.changes > 0; onClicked: root.run() }
                }
            }
        }
    }
}
