import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Files

// Barre latérale : emplacements, puis appareils (disques, clés USB, réseau).
Rectangle {
    id: root
    property url currentUrl
    property FolderModel source
    signal openRequested(url url)
    signal ejectRequested(url url)
    signal removeFavorite(url url)
    signal addFavorite(url url, string name)
    // Favoris (ADR 0059) : [{ name, url }], insérés entre les emplacements et les appareils.
    property var favorites: []
    readonly property var entries: {
        const fav = favorites.map(f => ({ name: f.name, url: f.url, icon: "folder", section: qsTr("Favoris"), favorite: true }))
        const i = places.findIndex(p => p.section !== places[0].section)
        return i < 0 ? places.concat(fav) : places.slice(0, i).concat(fav, places.slice(i))
    }
    signal dropRequested(var urls, url dest, bool copy)

    width: 210
    color: Theme.surfaceSunken
    property var places: source ? source.places() : []
    // Rafraîchit la liste des disques (branchement d'une clé USB).
    Timer { interval: 4000; running: true; repeat: true; onTriggered: { const p = root.source.places(); if (JSON.stringify(p) !== JSON.stringify(root.places)) root.places = p } }

    Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 1; color: Theme.border }

    ListView {
        anchors { fill: parent; margins: Theme.space2; topMargin: Theme.space4; bottomMargin: diskInfo.height + Theme.space3 }
        model: root.entries
        spacing: 1
        boundsBehavior: Flickable.StopAtBounds
        section.property: "section"
        section.delegate: Label {
            required property string section
            text: section.toUpperCase()
            level: Label.Tertiary; font.pixelSize: Theme.fsXs; font.letterSpacing: 0.6
            height: 30; leftPadding: Theme.space2; verticalAlignment: Text.AlignVCenter
        }
        delegate: Rectangle {
            id: place
            required property var modelData
            readonly property bool active: modelData.url.toString() === root.currentUrl.toString()
            width: ListView.view.width; height: 30
            radius: Theme.radiusSm
            color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : mouse.containsMouse ? Theme.surfaceHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Row {
                anchors { left: parent.left; leftMargin: Theme.space2; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                Icon { name: place.modelData.icon; width: 16; height: 16; color: place.active ? Theme.accentText : Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                Label { text: place.modelData.name; color: place.active ? Theme.accentText : Theme.text; font.weight: place.active ? Font.DemiBold : Font.Normal; elide: Text.ElideRight; width: parent.width - (place.modelData.ejectable ? 56 : 30) }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (m) => {
                    if (m.button === Qt.RightButton) {
                        if (place.modelData.favorite) { favMenu.target = place.modelData.url; favMenu.show(place) }
                    } else root.openRequested(place.modelData.url)
                }
            }
            // Clé USB ou disque externe monté : bouton d'éjection.
            IconButton {
                visible: place.modelData.ejectable === true
                flat: true; iconName: "arrow-up"; toolTip: qsTr("Éjecter")
                width: 26; height: 26
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                onClicked: root.ejectRequested(place.modelData.url)
            }
            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: (d) => { root.dropRequested(d.urls, place.modelData.url, d.proposedAction === Qt.CopyAction || (d.modifiers & Qt.ControlModifier)); d.accept() }
            }
            border.width: drop.containsDrag ? 2 : 0
            border.color: Theme.accentForeground
        }
    }

    // Espace disque : en bas de la barre, mis à jour avec les emplacements.
    Column {
        id: diskInfo
        property string summary: root.source ? (root.places, root.source.homeDiskSummary()) : ""
        visible: summary !== ""
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
        spacing: 2
        Label { text: qsTr("Disque"); level: Label.Tertiary; font.pixelSize: Theme.fsXs }
        Label { text: diskInfo.summary; level: Label.Secondary; font.pixelSize: Theme.fsSm; width: parent.width; elide: Text.ElideRight }
    }

    // Clic droit sur un favori.
    Menu {
        id: favMenu
        parent: root.Window.contentItem
        property url target
        model: [{ text: qsTr("Retirer des favoris") }]
        onTriggered: { open = false; root.removeFavorite(target) }
    }
}
