import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Applications par défaut (ADR 0059) : sept catégories, l'application qui ouvre chacune.
Column {
    id: page
    spacing: Theme.space2
    property var cats: []
    function reload() { cats = DefaultApps.categories() }
    onVisibleChanged: if (visible) reload()
    Component.onCompleted: if (visible) reload()

    Label {
        width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
        text: qsTr("Ces applications ouvrent vos fichiers et vos liens d'un double-clic. Pour un seul fichier, utilisez « Ouvrir avec… » dans Fichiers.")
        bottomPadding: Theme.space2
    }

    Repeater {
        model: page.cats
        delegate: SettingsRow {
            id: row
            required property var modelData
            title: modelData.label
            description: modelData.apps.length === 0 ? qsTr("Aucune application installée pour ce type.") : ""
            Row {
                spacing: Theme.space2
                Image {
                    visible: !!row.modelData.current.icon
                    source: row.modelData.current.icon ? "image://theme/" + row.modelData.current.icon : ""
                    width: 22; height: 22; sourceSize: Qt.size(44, 44)
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label {
                    visible: row.modelData.apps.length === 1
                    text: row.modelData.current.name || ""
                    anchors.verticalCenter: parent.verticalCenter
                }
                Button {
                    id: pickButton
                    visible: row.modelData.apps.length > 1
                    text: (row.modelData.current.name || qsTr("Choisir")) + "  ▾"
                    onClicked: { picker.categoryId = row.modelData.id; picker.apps = row.modelData.apps; picker.model = row.modelData.apps.map(a => ({ text: a.name, checked: a.id === row.modelData.current.id })); picker.show(pickButton) }
                }
            }
        }
    }

    Menu {
        id: picker
        parent: page.Window.contentItem
        property string categoryId
        property var apps: []
        onTriggered: (i) => { open = false; DefaultApps.setCategory(categoryId, apps[i].id); page.reload() }
    }
}
