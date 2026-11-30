import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Contenu du centre de contrôle : réseau, Bluetooth, concentration, apparence, son, batterie.
Column {
    spacing: Theme.space3
    width: 332

    Grid {
        columns: 2
        spacing: Theme.space2
        Tile {
            width: 162
            enabled: Network.available
            iconName: Network.wirelessEnabled ? "wifi" : "wifi-off"
            title: qsTr("Wi-Fi")
            subtitle: !Network.available ? qsTr("Indisponible")
                    : !Network.wirelessEnabled ? qsTr("Désactivé")
                    : Network.wireless ? Network.connectionName : qsTr("Activé")
            checked: Network.wirelessEnabled
            onClicked: Network.wirelessEnabled = !Network.wirelessEnabled
        }
        Tile {
            width: 162
            enabled: Bluetooth.available
            iconName: "bluetooth"
            title: qsTr("Bluetooth")
            subtitle: !Bluetooth.available ? qsTr("Indisponible") : Bluetooth.powered ? qsTr("Activé") : qsTr("Désactivé")
            checked: Bluetooth.powered
            onClicked: Bluetooth.powered = !Bluetooth.powered
        }
        Tile {
            width: 162
            iconName: Notifications.doNotDisturb ? "bell-off" : "bell"
            title: qsTr("Ne pas déranger")
            subtitle: Notifications.doNotDisturb ? qsTr("Activé") : qsTr("Désactivé")
            checked: Notifications.doNotDisturb
            onClicked: Preferences.setValue("notifications/dnd", !Notifications.doNotDisturb)
        }
        Tile {
            width: 162
            iconName: Theme.dark ? "moon" : "sun"
            title: qsTr("Apparence")
            subtitle: Theme.dark ? qsTr("Sombre") : qsTr("Claire")
            checked: Theme.dark
            onClicked: Preferences.setValue("appearance/dark", !Theme.dark)
        }
    }

    Column {
        visible: Audio.available
        spacing: 6
        width: parent.width
        Label { text: qsTr("Son"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
        Row {
            spacing: Theme.space2
            IconButton {
                flat: true
                width: 24; height: 24
                iconName: Audio.muted || Audio.volume === 0 ? "volume-off" : "volume"
                toolTip: Audio.muted ? qsTr("Réactiver le son") : qsTr("Couper le son")
                onClicked: Audio.muted = !Audio.muted
                anchors.verticalCenter: parent.verticalCenter
            }
            Slider {
                width: 300
                value: Audio.muted ? 0 : Audio.volume
                onMoved: (v) => Audio.volume = v
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        // Choix de la sortie audio, quand il y en a plusieurs.
        Column {
            id: sinkList
            property bool expanded: false
            visible: Audio.sinks.length > 1
            width: parent.width
            spacing: 2
            Component.onCompleted: Audio.refreshSinks()
            MenuItem {
                width: parent.width
                text: qsTr("Sortie : %1").arg((Audio.sinks.find(s => s.isDefault) || { name: "—" }).name)
                iconName: "volume"
                onTriggered: sinkList.expanded = !sinkList.expanded
            }
            Repeater {
                model: sinkList.expanded ? Audio.sinks : []
                delegate: MenuItem {
                    required property var modelData
                    width: sinkList.width
                    text: modelData.name
                    checked: modelData.isDefault
                    onTriggered: Audio.setDefaultSink(modelData.id)
                }
            }
        }
    }

    // Liste des réseaux Wi-Fi, dépliable.
    Column {
        id: wifiSection
        property bool open: false
        visible: Wifi.available
        width: parent.width
        spacing: Theme.space2
        MenuItem {
            width: parent.width
            iconName: "wifi"
            text: wifiSection.open ? qsTr("Masquer les réseaux Wi-Fi") : qsTr("Réseaux Wi-Fi…")
            onTriggered: wifiSection.open = !wifiSection.open
        }
        Loader {
            active: wifiSection.open
            width: parent.width
            sourceComponent: WifiNetworks { width: wifiSection.width; listHeight: 220 }
        }
    }
    // Appareils Bluetooth (ADR 0056) : la page des Paramètres (recherche, association).
    MenuItem {
        visible: Bluetooth.available
        width: parent.width
        iconName: "bluetooth"
        text: qsTr("Appareils Bluetooth…")
        onTriggered: { ShellState.close(); Session.launch("vinx-settings", ["--page", "bluetooth"]) }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.border }

    Item {
        width: parent.width
        height: 28
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: Battery.present
            Icon { name: Battery.charging ? "bolt" : "battery"; color: Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
            Label {
                level: Label.Secondary
                font.pixelSize: Theme.fsSm
                text: Battery.charging ? qsTr("Batterie %1 % · en charge").arg(Battery.percentage) : qsTr("Batterie %1 %").arg(Battery.percentage)
            }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 6
            IconButton {
                iconName: "sliders"
                toolTip: qsTr("Paramètres")
                onClicked: { ShellState.close(); Session.launch("vinx-settings") }
            }
            IconButton {
                iconName: "power"
                toolTip: qsTr("Éteindre…")
                onClicked: ShellState.askPower("all")
            }
        }
    }
}
