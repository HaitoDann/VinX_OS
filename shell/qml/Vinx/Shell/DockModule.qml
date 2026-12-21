import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Module du dock modulable (ADR 0084) : tout sauf les applications, qui restent dans Dock.qml.
// kind : launcher, media, clock, status, downloads, trash, separator.
// Hauteur = taille des icônes (en bas) ou largeur = taille des icônes (vertical), pour s'aligner sur les applications.
Item {
    id: mod
    property string kind
    property Item host
    readonly property bool vertical: host.vertical
    readonly property int size: host.iconSize
    readonly property int rev: Preferences.revision
    readonly property string screenName: Window.window && Window.window.screen ? Window.window.screen.name : ""
    // Nom lu par l'infobulle du dock et les lecteurs d'écran.
    readonly property string appName: ({ launcher: qsTr("Applications"), media: qsTr("Lecture en cours"), clock: qsTr("Horloge"),
                                         status: qsTr("Centre de contrôle"), downloads: qsTr("Téléchargements"), trash: qsTr("Corbeille"),
                                         separator: "" })[kind] || ""

    // Horloge : « time » (heure), « date » (heure et date, par défaut) ou « analog ».
    readonly property string clockStyle: { rev; const s = String(Preferences.value("dock/clockStyle", "date")); return ["time", "date", "analog"].indexOf(s) >= 0 ? s : "date" }
    readonly property bool clockSeconds: { rev; return String(Preferences.value("dock/clockSeconds", false)) === "true" }
    readonly property bool h24: { rev; return String(Preferences.value("clock/24h", true)) !== "false" }
    property date now: new Date()
    Timer { running: mod.kind === "clock"; repeat: true; interval: mod.clockSeconds ? 1000 : 10000; triggeredOnStart: true; onTriggered: mod.now = new Date() }

    // Taille du contenu (width/height : DockItem n'a pas de taille implicite) ; au moins une icône de côté.
    implicitWidth: vertical ? size : loader.item ? (kind === "separator" ? loader.item.width : Math.max(size, loader.item.width)) : size
    implicitHeight: !vertical ? size : loader.item ? (kind === "separator" ? loader.item.height : Math.max(size, loader.item.height)) : size
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: appName

    HoverHandler { id: hov; enabled: mod.kind !== "separator" }
    readonly property bool hovered: hov.hovered

    function screenRect() { return host.rectOf(mod) }

    Loader {
        id: loader
        anchors.centerIn: parent
        sourceComponent: ({ launcher: launcherC, media: mediaC, clock: clockC, status: statusC,
                            downloads: placeC, trash: placeC, separator: sepC })[mod.kind] || null
    }

    Component {
        id: sepC
        Rectangle {
            implicitWidth: mod.vertical ? mod.size - 8 : 1
            implicitHeight: mod.vertical ? 1 : mod.size - 8
            color: Theme.borderStrong
        }
    }

    Component {
        id: launcherC
        Rectangle {
            implicitWidth: mod.size; implicitHeight: mod.size
            radius: Theme.radiusLg
            color: Theme.accent
            Icon { anchors.centerIn: parent; name: "grid"; width: parent.width * 0.42; height: width; color: Theme.accentForeground }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.toggle("search", Qt.rect(0, 0, 0, 0), mod.screenName) }
        }
    }

    Component {
        id: placeC
        DockItem {
            id: place
            readonly property bool isTrash: mod.kind === "trash"
            appId: isTrash ? "user-trash" : "folder-download"
            appName: mod.appName
            base: mod.size; magnify: false; coordItem: mod.host
            scale: drop.containsDrag ? 1.18 : 1
            Behavior on scale { NumberAnimation { duration: Theme.durFast } }
            onClicked: { ShellState.close(); Session.launch("vinx-files", [isTrash ? "trash:/" : mod.host.downloadsPath]) }
            DropArea {
                id: drop
                anchors.fill: parent
                enabled: place.isTrash
                keys: ["text/uri-list"]
                onDropped: (d) => {
                    const paths = []
                    for (const u of d.urls) { const t = String(u); if (t.startsWith("file://")) paths.push(decodeURIComponent(t.slice(7))) }
                    if (paths.length) { Session.launch("gio", ["trash"].concat(paths)); d.accept(Qt.MoveAction) }
                }
            }
        }
    }

    Component {
        id: statusC
        Grid {
            columns: mod.vertical ? 1 : -1
            rows: mod.vertical ? -1 : 1
            spacing: Theme.space2
            verticalItemAlignment: Grid.AlignVCenter
            horizontalItemAlignment: Grid.AlignHCenter
            Icon { name: Network.connected ? "wifi" : "wifi-off"; width: 18; height: 18; color: Theme.text }
            Icon { visible: Audio.available; name: Audio.muted || Audio.volume === 0 ? "volume-off" : "volume"; width: 18; height: 18; color: Theme.text }
            BatteryIcon { visible: Battery.present; percentage: Battery.percentage; charging: Battery.charging }
            MouseArea {
                // Toute la zone du module ouvre le centre de contrôle (la Grid ne fait que poser les icônes).
                parent: mod; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggle("control", mod.screenRect(), mod.screenName)
            }
        }
    }

    Component {
        id: clockC
        Item {
            implicitWidth: mod.clockStyle === "analog" || mod.vertical ? mod.size : col.implicitWidth + Theme.space2 * 2
            implicitHeight: mod.clockStyle === "analog" ? mod.size : col.implicitHeight
            Column {
                id: col
                visible: mod.clockStyle !== "analog"
                anchors.centerIn: parent
                spacing: 0
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: mod.now.toLocaleTimeString(Qt.locale(), (mod.h24 ? "HH:mm" : "h:mm") + (mod.clockSeconds ? ":ss" : "") + (mod.h24 ? "" : " AP"))
                    font.pixelSize: mod.vertical ? Theme.fsSm : Theme.fsLg
                    font.weight: Font.DemiBold
                }
                Label {
                    visible: mod.clockStyle === "date"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: mod.now.toLocaleDateString(Qt.locale(), mod.vertical ? "d MMM" : "ddd d MMM")
                    font.pixelSize: Theme.fsXs
                    color: Theme.textSecondary
                }
            }
            // Cadran analogique dessiné (aiguilles des heures, minutes et, en option, secondes).
            Canvas {
                id: dial
                visible: mod.clockStyle === "analog"
                anchors.centerIn: parent
                width: mod.size * 0.86; height: width
                readonly property date t: mod.now
                onTChanged: requestPaint()
                onVisibleChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"), r = width / 2
                    c.reset()
                    c.translate(r, r)
                    c.beginPath(); c.arc(0, 0, r - 1.5, 0, Math.PI * 2)
                    c.fillStyle = Theme.surfaceWindow; c.fill()
                    c.lineWidth = 2; c.strokeStyle = Theme.text; c.stroke()
                    const hand = (a, len, w, col) => {
                        c.save(); c.rotate(a); c.beginPath(); c.moveTo(0, 2); c.lineTo(0, -len)
                        c.lineWidth = w; c.lineCap = "round"; c.strokeStyle = col; c.stroke(); c.restore()
                    }
                    const h = t.getHours() % 12, m = t.getMinutes(), s = t.getSeconds()
                    hand((h + m / 60) * Math.PI / 6, r * 0.5, 2.6, Theme.text)
                    hand((m + s / 60) * Math.PI / 30, r * 0.76, 2, Theme.text)
                    if (mod.clockSeconds) hand(s * Math.PI / 30, r * 0.8, 1, Theme.accent)
                    c.beginPath(); c.arc(0, 0, 2.4, 0, Math.PI * 2); c.fillStyle = Theme.accent; c.fill()
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.toggle("calendar", mod.screenRect(), mod.screenName) }
        }
    }

    // Média : pochette, titre, artiste et lecture/pause (en vertical, la pochette seule).
    Component {
        id: mediaC
        Row {
            spacing: Theme.space3
            Rectangle {
                width: mod.size * 0.8; height: width; radius: Theme.radiusMd
                color: Theme.accent; clip: true
                anchors.verticalCenter: parent.verticalCenter
                Image { anchors.fill: parent; source: Media.artUrl; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                Icon { anchors.centerIn: parent; visible: Media.artUrl == ""; name: "music"; width: 16; height: 16; color: Theme.accentForeground }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mod.vertical ? Media.playPause() : Media.raise() }
            }
            Column {
                visible: !mod.vertical
                anchors.verticalCenter: parent.verticalCenter
                width: 150
                spacing: 2
                Label { width: parent.width; elide: Text.ElideRight; text: Media.title || Media.player; font.pixelSize: Theme.fsSm; font.weight: Font.DemiBold
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.raise() } }
                Label { width: parent.width; elide: Text.ElideRight; text: Media.artist || Media.player; font.pixelSize: Theme.fsXs; color: Theme.textSecondary }
                Rectangle {
                    visible: Media.length > 0
                    width: parent.width; height: 3; radius: 1.5
                    color: Theme.surfaceActive
                    Rectangle { width: parent.width * Math.min(1, Media.position / Math.max(1, Media.length)); height: parent.height; radius: 1.5; color: Theme.accent }
                    MouseArea { anchors { fill: parent; margins: -5 } cursorShape: Qt.PointingHandCursor; onClicked: (m) => Media.seek(Media.length * m.x / width) }
                }
            }
            IconButton { visible: !mod.vertical; flat: true; anchors.verticalCenter: parent.verticalCenter; iconName: "skip-back"; enabled: Media.canGoPrevious
                         toolTip: qsTr("Précédent"); onClicked: Media.previous() }
            Rectangle {
                visible: !mod.vertical
                width: 32; height: 32; radius: 16
                color: Theme.text
                anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; color: Theme.surfaceGroup; width: 16; height: 16 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.playPause() }
                Accessible.role: Accessible.Button
                Accessible.name: Media.playing ? qsTr("Pause") : qsTr("Lecture")
            }
            IconButton { visible: !mod.vertical; flat: true; anchors.verticalCenter: parent.verticalCenter; iconName: "skip-forward"; enabled: Media.canGoNext
                         toolTip: qsTr("Suivant"); onClicked: Media.next() }
        }
    }
}
