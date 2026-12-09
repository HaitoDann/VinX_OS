import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Barre supérieure de VinX OS (34 px) : menu système à gauche, état du système et heure à droite.
Rectangle {
    id: bar
    // Nom de l'application active (fourni par le gestionnaire de tâches).
    readonly property string activeTitle: Tasks.backend && Tasks.backend.activeAppName ? Tasks.backend.activeAppName : qsTr("Bureau")
    property date now: new Date()

    implicitHeight: Theme.topbarHeight

    // Bouton associé à un panneau (ouverture au démarrage, tests).
    function findButton(panel) { return ({ system: systemButton, search: searchButton, control: statusButton, calendar: clockButton, spaces: spacesButton })[panel] }
    // Barre façon macOS (ADR 0074) : fine (30 px), très translucide et floutée par KWin ; le fond
    // d'écran transparaît. Sans effet verre : surface pleine.
    color: Theme.glass && !Theme.highContrast ? Qt.rgba(Theme.surfaceGlass.r, Theme.surfaceGlass.g, Theme.surfaceGlass.b, Theme.dark ? 0.42 : 0.46)
                                             : Theme.surfaceGlass
    Behavior on color { ColorAnimation { duration: Theme.durNormal } }

    // Barre épurée (ADR 0064) : plus de filet inférieur ; à droite, les espaces, la pilule d'état et l'heure.

    Timer {
        interval: 1000 * (60 - new Date().getSeconds())   // aligné sur la minute
        running: true; repeat: true
        onTriggered: { bar.now = new Date(); interval = 60000 }
    }

    // ---------- Gauche ----------
    Row {
        anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter }
        spacing: 2

        TopBarButton {
            id: systemButton
            panel: "system"
            Accessible.name: qsTr("Menu système")
            Icon { name: "vinx"; width: 19; height: 14; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
        }
        Label {
            text: bar.activeTitle
            font.weight: Font.DemiBold
            height: 24
            leftPadding: Theme.space2
            rightPadding: Theme.space2
        }
        // Menu global (si le module appmenu de KDE est disponible, hors mode démo).
        Loader {
            active: true
            source: "KdeAppMenu.qml"
            onStatusChanged: if (status === Loader.Error) active = false
        }
    }

    // ---------- Droite ----------
    Row {
        anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
        spacing: 2

        // Vue d'ensemble de KWin : toutes les fenêtres, réduites comprises (aussi Méta+W).
        TopBarButton {
            id: overviewButton
            objectName: "overviewButton"
            visible: false        // retiré de la barre (ADR 0064) : Méta+W ou coin… gardé pour les tests
            width: 0
            command: true
            Accessible.name: qsTr("Toutes les fenêtres")
            onActivated: Session.invokeKWinShortcut("Overview")
            Icon { name: "grid"; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
        }
        WorkspaceIndicator { id: spacesButton; anchors.verticalCenter: parent.verticalCenter }

        // Mises à jour en cours d'installation (arrière-plan) : progression, clic → Store.
        Item {
            visible: Updates.applying
            width: visible ? updRow.implicitWidth + Theme.space2 * 2 : 0
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Mises à jour en cours : %1 %").arg(Math.max(0, Updates.progress))
            Row {
                id: updRow
                anchors.centerIn: parent
                spacing: 5
                Icon { name: "download"; color: Theme.accentForeground; anchors.verticalCenter: parent.verticalCenter }
                Label { text: Math.max(0, Updates.progress) + " %"; font.pixelSize: Theme.fsSm; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { anchors.fill: parent; onClicked: Session.launch("vinx-updates") }
        }

        TopBarButton {
            id: searchButton
            visible: false        // retiré de la barre (ADR 0064) : la touche Méta ouvre la recherche
            width: 0
            panel: "search"
            Accessible.name: qsTr("Rechercher")
            Icon { name: "search"; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
        }

        // Zone de notification (ADR 0057) : icônes des applications (KDE Connect, Nextcloud…).
        // Clic : l'application ; clic droit : son menu.
        Repeater {
            model: Tray.items
            Item {
                id: trayItem
                required property var modelData
                width: 28; height: 28
                anchors.verticalCenter: parent.verticalCenter
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title || modelData.id
                Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: trayMouse.containsMouse ? Theme.surfaceHover : "transparent" }
                Image {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    sourceSize: Qt.size(36, 36)
                    source: trayItem.modelData.iconSource
                    smooth: true
                }
                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: (m) => {
                        const p = trayItem.mapToItem(null, 0, 0)
                        const scr = Window.window && Window.window.screen ? Window.window.screen.name : ""
                        const d = trayItem.modelData
                        if (m.button === Qt.MiddleButton) Tray.secondaryActivate(d.key, p.x, p.y + trayItem.height)
                        else if (m.button === Qt.RightButton || d.itemIsMenu) {
                            if (d.hasMenu) ShellState.openTrayMenu(Qt.rect(p.x, p.y, trayItem.width, trayItem.height + 6), d.key, scr)
                        } else Tray.activate(d.key, p.x, p.y + trayItem.height)
                    }
                }
            }
        }

        // Concentration en cours (ADR 0072) : pilule verte avec le temps restant ; un clic l'arrête.
        Rectangle {
            id: focusChip
            objectName: "focusChip"
            visible: ShellState.focusing
            anchors.verticalCenter: parent.verticalCenter
            width: focusRow.implicitWidth + Theme.space3 * 2; height: 24; radius: 12
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, focusMouse.containsMouse ? 0.34 : 0.22)
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Arrêter la concentration")
            Row {
                id: focusRow
                anchors.centerIn: parent
                spacing: 6
                Icon { name: "bell-off"; width: 14; height: 14; color: Theme.accentForeground; anchors.verticalCenter: parent.verticalCenter }
                Label {
                    text: focusMouse.containsMouse ? qsTr("Arrêter")
                          : ShellState.focusUntil < 0 ? qsTr("Concentration") : qsTr("Concentration · %1").arg(ShellState.focusLabel())
                    color: Theme.accentForeground; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm
                }
            }
            MouseArea { id: focusMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.stopFocus() }
        }

        // Présentation en cours (ADR 0072) : un clic revient à la normale.
        Rectangle {
            visible: ShellState.presenting
            anchors.verticalCenter: parent.verticalCenter
            width: presRow.implicitWidth + Theme.space3 * 2; height: 24; radius: 12
            color: presMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Arrêter la présentation")
            Row {
                id: presRow
                anchors.centerIn: parent
                spacing: 6
                Icon { name: "monitor"; width: 14; height: 14; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                Label { text: presMouse.containsMouse ? qsTr("Arrêter la présentation") : qsTr("Présentation"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
            }
            MouseArea { id: presMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.stopPresenting() }
        }

        // Enregistrement de l'écran en cours (ADR 0060) : point rouge, durée ; un clic arrête.
        Rectangle {
            id: recChip
            visible: ScreenRecorder.active
            property int secs: 0
            Timer {
                running: ScreenRecorder.active; repeat: true; interval: 1000; triggeredOnStart: true
                onTriggered: recChip.secs = Math.max(0, Math.floor((Date.now() - ScreenRecorder.startedAt.getTime()) / 1000))
            }
            anchors.verticalCenter: parent.verticalCenter
            width: recRow.implicitWidth + Theme.space3 * 2; height: 24; radius: 12
            color: recMouse.containsMouse ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.26) : Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.16)
            Accessible.name: qsTr("Arrêter l'enregistrement de l'écran")
            Row {
                id: recRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Rectangle {
                    width: 8; height: 8; radius: 4; color: Theme.danger; anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { running: recChip.visible; loops: Animation.Infinite; NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
                }
                Label {
                    text: String(Math.floor(recChip.secs / 60)).padStart(2, "0") + ":" + String(recChip.secs % 60).padStart(2, "0") + " · " + qsTr("Arrêter")
                    color: Theme.danger; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm
                }
            }
            MouseArea { id: recMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ScreenRecorder.stop() }
        }

        TopBarButton {
            id: statusButton
            panel: "control"
            pill: false     // icônes d'état posées sur la barre, sans pilule (ADR 0074)
            spacing: Theme.space2
            Accessible.name: qsTr("Centre de contrôle")
            // Barre minimale : un indicateur n'apparaît que s'il apporte une information
            // (Wi-Fi, réseau coupé, son coupé, Ne pas déranger, batterie).
            // Musique en cours (ADR 0067) : petit indicateur discret.
            Icon {
                id: mediaIcon
                visible: Media.playing
                name: "music"
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Icon {
                id: netIcon
                visible: Network.available && (!Network.connected || Network.wireless)
                name: Network.connected ? "wifi" : "wifi-off"
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Icon {
                id: muteIcon
                visible: Audio.available && (Audio.muted || Audio.volume === 0)
                name: "volume-off"
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Icon {
                id: dndIcon
                visible: Notifications.doNotDisturb
                name: "bell-off"
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Row {
                id: batteryRow
                visible: Battery.present
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                BatteryIcon { percentage: Battery.percentage; charging: Battery.charging; anchors.verticalCenter: parent.verticalCenter }
                // Pourcentage : seulement quand il devient utile (batterie faible) ou si demandé.
                Label {
                    visible: Battery.percentage <= 20 || (Preferences.revision >= 0 && String(Preferences.value("topbar/batteryPercent", false)) === "true")
                    text: Battery.percentage + " %"; level: Label.Secondary; font.pixelSize: Theme.fsSm
                }
            }
            // Rien à signaler : une icône discrète donne accès au centre de contrôle.
            Icon {
                visible: !netIcon.visible && !muteIcon.visible && !dndIcon.visible && !batteryRow.visible
                name: "sliders"
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        TopBarButton {
            id: clockButton
            panel: "calendar"
            Accessible.name: qsTr("Calendrier et notifications")
            Label {
                text: bar.now.toLocaleString(Qt.locale(), (Preferences.revision >= 0 && (String(Preferences.value("topbar/showDate", true)) === "false" ? "" : "ddd d MMM  ")
                      + (String(Preferences.value("clock/24h", true)) === "false" ? "h:mm AP" : "HH:mm")))
                font.weight: Font.Medium
            }
        }
    }
}
