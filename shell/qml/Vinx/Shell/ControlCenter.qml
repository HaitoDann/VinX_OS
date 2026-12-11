import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Centre de contrôle en modules (maquette 9, ADR 0075) : connexions, concentration, apparence,
// son, musique, puis réseaux, appareils et batterie.
Column {
    id: cc
    spacing: Theme.space2
    width: 332

    // Ligne de module : pastille ronde (accent si actif), titre et état.
    component ModuleRow: Item {
        id: row
        property string iconName
        property string title
        property string subtitle
        property bool checked: false
        signal clicked()
        height: 46
        activeFocusOnTab: true
        Keys.onSpacePressed: clicked()
        Accessible.role: Accessible.CheckBox
        Accessible.name: title
        Accessible.checked: checked
        opacity: enabled ? 1 : 0.5
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: rowMouse.containsMouse ? Theme.surfaceHover : "transparent"
            border.width: row.activeFocus ? 2 : 0
            border.color: Theme.accentForeground
        }
        Rectangle {
            id: dot
            x: 6; anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32; radius: 16
            color: row.checked ? Theme.accent : Theme.surfaceActive
            Behavior on color { ColorAnimation { duration: Theme.reduceMotion ? 0 : 150 } }
            Icon { anchors.centerIn: parent; width: 16; height: 16; name: row.iconName; color: row.checked ? Theme.accentText : Theme.text }
        }
        Column {
            anchors { left: dot.right; leftMargin: 10; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            Label { width: parent.width; text: row.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm; elide: Text.ElideRight }
            Label { width: parent.width; text: row.subtitle; level: Label.Secondary; font.pixelSize: Theme.fsXs; elide: Text.ElideRight; visible: text !== "" }
        }
        MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.clicked() }
    }
    // Fond d'un module : verre clair, coins doux.
    component Module: Rectangle {
        radius: Theme.radiusLg
        color: Theme.surfaceGroup
        border.width: 1; border.color: Theme.border
    }

    Row {
        spacing: Theme.space2
        // Connexions : Wi-Fi, Bluetooth, mode avion.
        Module {
            width: 168; height: connCol.height + 12
            Column {
                id: connCol
                x: 4; y: 6; width: parent.width - 8
                ModuleRow {
                    width: parent.width
                    enabled: Network.available
                    iconName: Network.wirelessEnabled ? "wifi" : "wifi-off"
                    title: qsTr("Wi-Fi")
                    subtitle: !Network.available ? qsTr("Indisponible")
                            : !Network.wirelessEnabled ? qsTr("Désactivé")
                            : Network.wireless ? Network.connectionName : qsTr("Activé")
                    checked: Network.wirelessEnabled
                    onClicked: Network.wirelessEnabled = !Network.wirelessEnabled
                }
                ModuleRow {
                    width: parent.width
                    enabled: Bluetooth.available
                    iconName: "bluetooth"
                    title: qsTr("Bluetooth")
                    subtitle: !Bluetooth.available ? qsTr("Indisponible") : Bluetooth.powered ? qsTr("Activé") : qsTr("Désactivé")
                    checked: Bluetooth.powered
                    onClicked: Bluetooth.powered = !Bluetooth.powered
                }
                ModuleRow {
                    readonly property bool airplane: (!Network.available || !Network.wirelessEnabled) && (!Bluetooth.available || !Bluetooth.powered)
                    width: parent.width
                    enabled: Network.available || Bluetooth.available
                    iconName: "plane"
                    title: qsTr("Mode avion")
                    subtitle: airplane ? qsTr("Activé") : qsTr("Désactivé")
                    checked: airplane
                    onClicked: {
                        const on = !airplane
                        if (Network.available) Network.wirelessEnabled = !on
                        if (Bluetooth.available) Bluetooth.powered = !on
                    }
                }
            }
        }
        Column {
            spacing: Theme.space2
            // Concentration (ADR 0072) : Ne pas déranger pour une durée choisie.
            Module {
                width: 156; height: (connCol.height + 12 - Theme.space2) / 2
                ModuleRow {
                    id: focusTile
                    property bool choosing: false
                    x: 4; width: parent.width - 8; anchors.verticalCenter: parent.verticalCenter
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
            }
            Module {
                width: 156; height: (connCol.height + 12 - Theme.space2) / 2
                ModuleRow {
                    x: 4; width: parent.width - 8; anchors.verticalCenter: parent.verticalCenter
                    iconName: Theme.dark ? "moon" : "sun"
                    title: qsTr("Apparence")
                    subtitle: Theme.dark ? qsTr("Sombre") : qsTr("Claire")
                    checked: Theme.dark
                    onClicked: Preferences.setValue("appearance/dark", !Theme.dark)
                }
            }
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

    // Luminosité de l'écran intégré (ADR 0076), même forme que le Son.
    Module {
        visible: Brightness.available
        width: parent.width
        height: brightCol.height + 20
        Column {
            id: brightCol
            x: 12; y: 10
            spacing: 6
            width: parent.width - 24
            Label { text: qsTr("Luminosité"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
            Row {
                spacing: Theme.space2
                Item { width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                       Icon { anchors.centerIn: parent; name: "brightness"; width: 16; height: 16; color: Theme.textSecondary } }
                Slider {
                    objectName: "brightnessSlider"
                    width: brightCol.width - 32
                    value: Brightness.value
                    onMoved: (v) => Brightness.value = v
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    Module {
        visible: Audio.available
        width: parent.width
        height: soundModule.height + 20
    Column {
        id: soundModule
        x: 12; y: 10
        spacing: 6
        width: parent.width - 24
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
                width: soundModule.width - 32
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
