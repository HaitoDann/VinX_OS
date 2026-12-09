import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import QtQuick.Shapes

// Contenu du centre de contrôle : réseau, Bluetooth, concentration, apparence, son, batterie.
Column {
    id: cc
    spacing: Theme.space3
    width: 332

    // Ouverture (ADR 0075) : l'icône fusionnée de la barre se divise ; chaque morceau s'envole
    // vers son module (tuiles décalées, léger rebond) et l'arc se déroule en curseur du son.
    property real unfold: 1
    property real originX: width - 20
    readonly property real originY: -24
    function play(ox) {
        originX = ox
        if (Theme.reduceMotion) { unfold = 1; return }
        unfoldAnim.restart()
    }
    NumberAnimation { id: unfoldAnim; target: cc; property: "unfold"; from: 0; to: 1; duration: 720; easing.type: Easing.Linear }
    function step(i) {
        const t = Math.max(0, Math.min(1, (unfold - i * 0.07) / 0.62))
        const c1 = 1.25, c3 = c1 + 1   // Easing « back » : léger dépassement puis retour
        return t <= 0 ? 0 : 1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2)
    }
    component Flyer: Translate {
        property Item target
        required property real e
        x: target ? (1 - e) * (cc.originX - (target.x + target.width / 2)) : 0
        y: target ? (1 - e) * (cc.originY - (target.y + target.height / 2)) : 0
    }

    Grid {
        columns: 2
        spacing: Theme.space2
        Tile {
            id: tile0
            readonly property real e: cc.step(0)
            scale: 0.2 + 0.8 * Math.max(0, e)
            opacity: Math.min(1, e * 3)
            transform: Flyer { target: tile0; e: tile0.e }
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
            id: tile1
            readonly property real e: cc.step(1)
            scale: 0.2 + 0.8 * Math.max(0, e)
            opacity: Math.min(1, e * 3)
            transform: Flyer { target: tile1; e: tile1.e }
            width: 162
            enabled: Bluetooth.available
            iconName: "bluetooth"
            title: qsTr("Bluetooth")
            subtitle: !Bluetooth.available ? qsTr("Indisponible") : Bluetooth.powered ? qsTr("Activé") : qsTr("Désactivé")
            checked: Bluetooth.powered
            onClicked: Bluetooth.powered = !Bluetooth.powered
        }
        // Concentration (ADR 0072) : Ne pas déranger pour une durée choisie.
        Tile {
            id: focusTile
            readonly property real e: cc.step(2)
            scale: 0.2 + 0.8 * Math.max(0, e)
            opacity: Math.min(1, e * 3)
            transform: Flyer { target: focusTile; e: focusTile.e }
            width: 162
            property bool choosing: false
            iconName: Notifications.doNotDisturb ? "bell-off" : "bell"
            title: qsTr("Concentration")
            subtitle: ShellState.focusing ? (ShellState.focusUntil < 0 ? qsTr("Sans fin")
                                             : qsTr("Jusqu'à %1").arg(new Date(ShellState.focusUntil).toLocaleTimeString(Qt.locale(), "HH:mm")))
                    : Notifications.doNotDisturb ? qsTr("Ne pas déranger") : qsTr("Désactivée")
            checked: Notifications.doNotDisturb
            onClicked: {
                if (ShellState.focusing) ShellState.stopFocus()
                else if (Notifications.doNotDisturb) Preferences.setValue("notifications/dnd", false)
                else { choosing = !choosing; return }
                choosing = false
            }
        }
        Tile {
            id: tile3
            readonly property real e: cc.step(3)
            scale: 0.2 + 0.8 * Math.max(0, e)
            opacity: Math.min(1, e * 3)
            transform: Flyer { target: tile3; e: tile3.e }
            width: 162
            iconName: Theme.dark ? "moon" : "sun"
            title: qsTr("Apparence")
            subtitle: Theme.dark ? qsTr("Sombre") : qsTr("Claire")
            checked: Theme.dark
            onClicked: Preferences.setValue("appearance/dark", !Theme.dark)
        }
    }

    // Durée de la concentration (ouverte par la tuile).
    Column {
        visible: focusTile.choosing && !ShellState.focusing
        width: parent.width
        spacing: Theme.space2
        Label { text: qsTr("Se concentrer pendant…"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
        Row {
            spacing: Theme.space1
            Repeater {
                model: [ { k: "25", t: qsTr("25 min") }, { k: "60", t: qsTr("1 h") }, { k: "tomorrow", t: qsTr("Jusqu'à demain") }, { k: "forever", t: qsTr("Sans fin") } ]
                Rectangle {
                    required property var modelData
                    objectName: "focus-" + modelData.k
                    height: 30; width: chip.implicitWidth + Theme.space3 * 2; radius: 15
                    color: chipMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                    Label { id: chip; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Theme.fsSm }
                    MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true
                                onClicked: { focusTile.choosing = false; ShellState.startFocus(parent.modelData.k) } }
                }
            }
        }
        Label {
            width: parent.width; wrapMode: Text.WordWrap
            text: String(Preferences.value("focus/allowUrgent", true)) === "false" ? qsTr("Toutes les bulles sont retenues ; un résumé s'affiche à la fin.")
                                                                                    : qsTr("Les bulles sont retenues (sauf appels et alarmes) ; un résumé s'affiche à la fin.")
            level: Label.Tertiary; font.pixelSize: Theme.fsXs
        }
    }

    // Lecteur de musique (ADR 0067) : lecteur MPRIS en cours (Spotify, VLC, Firefox…).
    Rectangle {
        id: mediaCard
        visible: Media.available && Media.title !== ""
        width: parent.width
        height: 96
        radius: Theme.radiusLg
        color: Theme.surfaceGroup
        border.width: 1; border.color: Theme.border
        Rectangle {
            id: cover
            x: 12; anchors.verticalCenter: parent.verticalCenter
            width: 72; height: 72; radius: Theme.radiusMd
            color: Theme.surfaceActive
            clip: true
            Icon { anchors.centerIn: parent; name: "music"; color: Theme.textSecondary; visible: art.status !== Image.Ready }
            Image {
                id: art
                anchors.fill: parent
                source: Media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(144, 144)
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { ShellState.close(); Media.raise() } }
        }
        Column {
            anchors { left: cover.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 4
            Label { width: parent.width; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Label { width: parent.width; text: Media.artist ? Media.artist + " · " + Media.player : Media.player; level: Label.Secondary; font.pixelSize: Theme.fsSm; elide: Text.ElideRight }
            // Progression (cliquable pour se déplacer dans le morceau).
            Rectangle {
                visible: Media.length > 0
                width: parent.width; height: 4; radius: 2
                color: Theme.surfaceActive
                Rectangle { width: parent.width * Math.min(1, Media.position / Math.max(1, Media.length)); height: parent.height; radius: 2; color: Theme.accent }
                MouseArea { anchors { fill: parent; margins: -6 } onClicked: (m) => Media.seek(Media.length * m.x / width) }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space3
                IconButton { flat: true; iconName: "skip-back"; enabled: Media.canGoPrevious; toolTip: qsTr("Précédent"); onClicked: Media.previous(); anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    width: 32; height: 32; radius: 16
                    color: Theme.text
                    anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; color: Theme.surfaceGroup; width: 16; height: 16 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.playPause() }
                    Accessible.role: Accessible.Button
                    Accessible.name: Media.playing ? qsTr("Pause") : qsTr("Lecture")
                }
                IconButton { flat: true; iconName: "skip-forward"; enabled: Media.canGoNext; toolTip: qsTr("Suivant"); onClicked: Media.next(); anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    Column {
        id: soundModule
        visible: Audio.available
        readonly property real e: cc.step(4)
        opacity: Math.min(1, Math.max(0, (cc.unfold - 0.45) * 3))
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

    // L'arc de l'icône, qui s'envole vers le curseur du son puis s'efface.
    Item {
        id: arcPiece
        parent: cc.parent   // hors de la colonne : position libre
        z: 10
        visible: cc.unfold < 1 && soundModule.visible
        readonly property real e: Math.max(0, Math.min(1, cc.unfold / 0.6))
        readonly property real tx: soundModule.x + soundModule.width / 2
        readonly property real ty: soundModule.y + 24
        width: 0; height: 0
        x: cc.originX + (tx - cc.originX) * e
        y: cc.originY + (ty - cc.originY) * e
        opacity: 1 - Math.max(0, (cc.unfold - 0.45) / 0.3)
        Shape {
            x: -width / 2; y: -height / 2
            width: 300; height: 150
            scale: 0.06 + 0.94 * arcPiece.e
            layer.enabled: true; layer.samples: 4
            ShapePath {
                strokeColor: Theme.text; strokeWidth: 6 / Math.max(0.1, 0.06 + 0.94 * arcPiece.e); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                startX: 10; startY: 145
                PathArc { x: 290; y: 145; radiusX: 140; radiusY: 140 }
            }
        }
    }
}
