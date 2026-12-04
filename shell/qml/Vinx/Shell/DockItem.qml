import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import "AppStyle.js" as AppStyle

// Icône du dock : agrandissement selon la distance au pointeur, indicateur d'ouverture.
Item {
    id: item
    property string appId
    property string appName
    property bool running: false
    property bool active: false
    property int windows: 0
    // État des fenêtres : [{ title, minimized, active }] (points pleins / creux).
    property var windowStates: []
    property real pointerX: -1          // position du pointeur dans coordItem (-1 : hors du dock)
    property Item coordItem: parent
    property bool magnify: true
    signal clicked()
    signal contextRequested()

    readonly property var style: AppStyle.forApp(appId)
    // Icône du thème : nom donné par le fichier .desktop (Icon=), sinon l'identifiant.
    readonly property string themeIcon: {
        if (style !== null || !appId) return ""
        const icon = Applications.info(appId).icon || appId
        return icon[0] === "/" ? "file://" + icon : "image://theme/" + icon
    }
    property real base: Theme.dockIcon
    readonly property real size: {
        if (!magnify || pointerX < 0) return base
        // Centre au repos (bord gauche + demi-taille normale) : lire width, qui vaut size, bouclait.
        const c = mapToItem(coordItem, 0, 0).x + base / 2
        const d = Math.abs(pointerX - c)
        const range = base * 3
        const k = d > range ? 0 : (Math.cos(d / range * Math.PI) + 1) / 2
        return base + base * 0.33 * k
    }

    width: size
    height: base
    Behavior on width { enabled: item.pointerX < 0; NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: appName

    Item {
        id: icon
        width: item.size; height: item.size
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        scale: mouse.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: Theme.durFast } }
        // Mouvement (ADR 0071) : l'icône monte de 4 px au survol ; au lancement d'une application
        // fermée, un rebond unique (aucun si « Réduire les animations »).
        transform: Translate {
            id: lift
            property real bounce: 0
            y: -(mouse.containsMouse && !Theme.reduceMotion ? 4 : 0) - bounce
            Behavior on y { enabled: lift.bounce === 0; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
        }
        SequentialAnimation {
            id: launchBounce
            NumberAnimation { target: lift; property: "bounce"; to: 14; duration: 160; easing.type: Easing.OutQuad }
            NumberAnimation { target: lift; property: "bounce"; to: 0; duration: 260; easing.type: Easing.OutBounce }
        }

        AppIcon {
            anchors.fill: parent
            visible: item.style !== null
            size: item.size
            iconName: item.style ? item.style.glyph : ""
            tint: item.style ? item.style.tint : "#5F6270"
            art: item.style && item.style.art ? item.style.art : ""
        }
        // Applications tierces : leur logo officiel, en pleine taille, sans tuile ni bordure (ADR 0046).
        Item {
            anchors.fill: parent
            visible: item.style === null
            Image {
                id: themeImage
                anchors.centerIn: parent
                width: parent.width * 0.92; height: width
                sourceSize: Qt.size(width * 2, height * 2)
                source: item.themeIcon
                smooth: true
            }
        }
        // Application sans icône (ou icône introuvable) : pictogramme VinX neutre plutôt qu'une tuile vide.
        AppIcon {
            anchors.fill: parent
            visible: item.style === null && !(themeImage.status === Image.Ready && themeImage.implicitWidth > 1)
            size: item.size
            iconName: "grid"
            tint: "#8A8983"
        }
    }

    // Indicateur : un point par fenêtre (trois au maximum) ; plein = visible, creux = réduite.
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 3 }
        spacing: 3
        Repeater {
            model: item.running ? (item.windowStates.length > 0 ? item.windowStates.slice(0, 3)
                                                                  : [{ minimized: false }]) : []
            Rectangle {
                required property var modelData
                width: 5; height: 5; radius: 2.5
                color: modelData.minimized ? "transparent" : Theme.text
                border.width: modelData.minimized ? 1 : 0
                border.color: Theme.text
                opacity: item.active ? 0.9 : modelData.minimized ? 0.7 : 0.5
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onClicked: (m) => {
            if (m.button === Qt.RightButton) { item.contextRequested(); return }
            if (!item.running && !Theme.reduceMotion) launchBounce.restart()
            item.clicked()
        }
    }
    readonly property bool hovered: mouse.containsMouse
}
