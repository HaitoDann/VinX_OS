import QtQuick
import Vinx.Theme
import Vinx.System
import Vinx.Controls
import QtQuick.Shapes

// Fond d'écran (en session VinX, plasmashell ne le dessine plus).
Rectangle {
    id: bg
    readonly property string source: { Preferences.revision; return Preferences.value("desktop/wallpaper",
        "/usr/share/wallpapers/VinX-Logo/contents/images/3840x2160.png") }
    // Fond retiré (violets et biseau, ADR 0040) encore choisi : retour au fond par défaut « VinX Logo ».
    Component.onCompleted: if (/\/wallpapers\/(VinX|VinX-Minimal|VinX-Biseau)\//.test(source)) Preferences.setValue("desktop/wallpaper", "/usr/share/wallpapers/VinX-Logo/contents/images/3840x2160.png")
    // Widgets et menu contextuel du bureau.
    property bool interactive: true
    gradient: Gradient {
        GradientStop { position: 0; color: Theme.dark ? "#1C1D21" : "#EDEDF0" }
        GradientStop { position: 1; color: Theme.dark ? "#0F1012" : "#DCDCE0" }
    }
    // « VinX Logo » (clair : suit le thème ; sombre : toujours sombre) est dessiné en direct à la couleur d'accent.
    readonly property var logoMatch: /\/VinX-Logo(-Sombre)?\//.exec(source)
    LogoWallpaper {
        anchors.fill: parent
        visible: bg.logoMatch !== null
        dark: bg.logoMatch !== null && bg.logoMatch[1] !== undefined ? true : Theme.dark
    }
    Image {
        anchors.fill: parent
        visible: status === Image.Ready && bg.logoMatch === null
        source: bg.logoMatch === null && Session.fileExists(bg.source) ? "file://" + bg.source : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(bg.width, bg.height)
    }

    // Arrivée sur le bureau (ADR 0061), une fois par session : le noir s'efface, la grille s'éclaire
    // depuis le centre (disque qui s'élargit), un halo vert passe derrière le logo.
    Item {
        id: arrival
        anchors.fill: parent
        z: 50
        visible: progress < 1
        property real progress: ShellState.arriving ? 0 : 1
        NumberAnimation { id: reveal; target: arrival; property: "progress"; from: 0; to: 1; duration: Theme.reduceMotion ? 0 : 1100; easing.type: Easing.InOutCubic }
        Connections {
            target: ShellState
            function onArrivingChanged() {
                if (ShellState.arriving) { reveal.stop(); arrival.progress = 0 }
                else reveal.restart()
            }
        }
        // Centre du logo dans la composition « VinX Logo » (3840 × 2160, recadrée) ; sinon centre de l'écran.
        readonly property real unit: Math.max(width / 3840, height / 2160)
        readonly property real cx: bg.logoMatch !== null ? (width - 3840 * unit) / 2 + (1680 + 512 * 1.8164) * unit : width / 2
        readonly property real cy: bg.logoMatch !== null ? (height - 2160 * unit) / 2 + (510 + 367.5 * 1.8164) * unit : height / 2
        readonly property real diag: Math.sqrt(Math.max(cx, width - cx) ** 2 + Math.max(cy, height - cy) ** 2)
        // Halo d'accent derrière le logo.
        Shape {
            anchors.fill: parent
            opacity: Math.max(0, Math.sin(arrival.progress * Math.PI)) * 0.7
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: arrival.cx; centerY: arrival.cy
                    focalX: centerX; focalY: centerY
                    centerRadius: Math.max(1, Math.min(arrival.width, arrival.height) * (0.25 + 0.25 * arrival.progress))
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
                startX: 0; startY: 0
                PathLine { x: arrival.width; y: 0 }
                PathLine { x: arrival.width; y: arrival.height }
                PathLine { x: 0; y: arrival.height }
                PathLine { x: 0; y: 0 }
            }
        }
        // Voile sombre percé d'un disque qui grandit depuis le centre.
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: arrival.cx; centerY: arrival.cy
                    focalX: centerX; focalY: centerY
                    centerRadius: Math.max(1, arrival.diag * 1.25 * arrival.progress)
                    focalRadius: 0
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.82; color: "transparent" }
                    GradientStop { position: 1.0; color: "#050806" }
                }
                startX: 0; startY: 0
                PathLine { x: arrival.width; y: 0 }
                PathLine { x: arrival.width; y: arrival.height }
                PathLine { x: 0; y: arrival.height }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: bg.interactive
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        onClicked: (m) => {
            if (m.button === Qt.RightButton)
                ShellState.openDesktopMenu(Qt.rect(m.x, m.y, 1, 1), Window.window && Window.window.screen ? Window.window.screen.name : "")
            else ShellState.close()
        }
    }
    // Icônes du bureau (ADR 0048), sur le premier écran seulement ; désactivables dans Paramètres → Bureau.
    DesktopIcons {
        anchors.fill: parent
        visible: bg.interactive && !ShellState.presentHideIcons && (Preferences.revision >= 0 && String(Preferences.value("desktop/icons", true)) !== "false")
                 && (!Window.window || !Window.window.screen || Qt.application.screens.length === 0 || Window.window.screen.name === Qt.application.screens[0].name)
    }
    // Dock à gauche : les widgets se décalent pour ne pas passer dessous.
    DesktopWidgets {
        anchors.fill: parent
        anchors.leftMargin: (Preferences.revision >= 0 && String(Preferences.value("dock/position", "bottom")) === "left") ? Theme.dockIcon + Theme.space6 * 2 : 0
        visible: bg.interactive
    }
}
