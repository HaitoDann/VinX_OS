import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Bluetooth (ADR 0056) : activer, appareils associés (connecter, déconnecter, oublier),
// recherche de nouveaux appareils et association en un clic.
Column {
    id: page
    spacing: Theme.space2
    property string message: ""
    // La recherche s'arrête en quittant la page (elle use la batterie et gêne le Wi-Fi).
    onVisibleChanged: if (!visible && Bluetooth.discovering) Bluetooth.stopDiscovery()
    Connections { target: Bluetooth; function onFailed(msg) { page.message = msg } }

    function kindLabel(k) {
        return k === "audio" ? qsTr("Casque, écouteurs ou enceinte") : k === "input" ? qsTr("Souris, clavier ou manette")
             : k === "phone" ? qsTr("Téléphone") : k === "computer" ? qsTr("Ordinateur") : qsTr("Appareil")
    }
    readonly property var paired: Bluetooth.devices.filter(d => d.paired)
    readonly property var found: Bluetooth.devices.filter(d => !d.paired)

    Label { visible: !Bluetooth.available; text: qsTr("Aucun adaptateur Bluetooth détecté sur cet ordinateur."); level: Label.Secondary }

    SettingsRow {
        visible: Bluetooth.available
        title: qsTr("Bluetooth")
        description: Bluetooth.powered ? qsTr("Activé : les appareils associés se reconnectent seuls.") : qsTr("Désactivé.")
        Switch { checked: Bluetooth.powered; onToggled: (c) => Bluetooth.powered = c }
    }

    // Message (échec d'association ou de connexion)
    Rectangle {
        visible: page.message !== ""
        width: parent.width; height: msg.implicitHeight + Theme.space3 * 2; radius: Theme.radiusMd
        color: Theme.surfaceSunken; border.width: 1; border.color: Theme.danger
        Label { id: msg; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space4 }
                text: page.message; wrapMode: Text.WordWrap }
        Timer { running: parent.visible; interval: 9000; onTriggered: page.message = "" }
    }

    Label { visible: Bluetooth.powered; text: qsTr("MES APPAREILS"); level: Label.Secondary; font.pixelSize: Theme.fsXs; font.letterSpacing: 0.8; height: 28; verticalAlignment: Text.AlignBottom }
    Label { visible: Bluetooth.powered && page.paired.length === 0; text: qsTr("Aucun appareil associé pour l'instant."); level: Label.Secondary }
    Repeater {
        model: Bluetooth.powered ? page.paired : []
        delegate: SettingsRow {
            required property var modelData
            title: modelData.name
            description: Bluetooth.busy === modelData.path ? qsTr("Connexion…")
                       : (modelData.connected ? qsTr("Connecté") : qsTr("Non connecté")) + " · " + page.kindLabel(modelData.kind)
            Row {
                spacing: Theme.space2
                Button {
                    text: modelData.connected ? qsTr("Déconnecter") : qsTr("Connecter")
                    variant: modelData.connected ? Button.Secondary : Button.Primary
                    enabled: Bluetooth.busy === ""
                    onClicked: modelData.connected ? Bluetooth.disconnectDevice(modelData.path) : Bluetooth.connectDevice(modelData.path)
                }
                Button { text: qsTr("Oublier"); variant: Button.Ghost; enabled: Bluetooth.busy === ""; onClicked: Bluetooth.forgetDevice(modelData.path) }
            }
        }
    }

    Item { width: 1; height: Theme.space2; visible: Bluetooth.powered }
    SettingsRow {
        visible: Bluetooth.powered
        title: qsTr("Ajouter un appareil")
        description: Bluetooth.discovering
            ? qsTr("Recherche en cours… Mettez votre casque, souris ou clavier en mode d'association (souvent un appui long sur son bouton).")
            : qsTr("Recherche les appareils Bluetooth à proximité.")
        Button {
            text: Bluetooth.discovering ? qsTr("Arrêter") : qsTr("Rechercher")
            variant: Bluetooth.discovering ? Button.Secondary : Button.Primary
            onClicked: Bluetooth.discovering ? Bluetooth.stopDiscovery() : Bluetooth.startDiscovery()
        }
    }
    Repeater {
        model: Bluetooth.powered ? page.found : []
        delegate: SettingsRow {
            required property var modelData
            title: modelData.name
            description: Bluetooth.busy === modelData.path ? qsTr("Association… Confirmez sur l'appareil si un code s'affiche.") : page.kindLabel(modelData.kind)
            Button { text: qsTr("Associer"); variant: Button.Primary; enabled: Bluetooth.busy === ""; onClicked: Bluetooth.connectDevice(modelData.path) }
        }
    }
    Label {
        visible: Bluetooth.powered && Bluetooth.discovering && page.found.length === 0
        text: qsTr("Aucun nouvel appareil trouvé pour l'instant.")
        level: Label.Secondary
    }
}
