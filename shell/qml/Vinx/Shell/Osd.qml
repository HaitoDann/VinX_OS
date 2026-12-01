import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Bulle de retour des touches du clavier (volume, luminosité, micro, disposition…) : pilule en bas
// au centre, au-dessus du dock, qui s'efface après 1,5 s (ADR 0028).
Item {
    id: osd
    // Espace (ADR 0044) : pilule ajustée au nom ; autres bulles : largeur fixe (jauge).
    width: kind === "space" ? Math.round(Math.max(160, Math.min(300, nameMetrics.advanceWidth + 16 + Theme.space3 + Theme.space5 * 2 + 4))) : 300
    TextMetrics { id: nameMetrics; font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd; font.weight: Font.DemiBold; text: osd.text }
    height: 52
    property string kind: ""
    property string icon: "volume"
    property int percent: -1
    property string text: ""
    property bool shown: false
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
    scale: shown ? 1 : 0.92
    Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 280; easing.type: Easing.OutBack } }
    transform: Translate { y: osd.shown ? 0 : 14; Behavior on y { NumberAnimation { duration: Theme.reduceMotion ? 0 : 280; easing.type: Easing.OutBack } } }

    function show(k, i, p, t) {
        // Première apparition : la jauge part de zéro et se remplit jusqu'à la valeur (ADR 0061).
        if (!shown && p >= 0 && !Theme.reduceMotion) { fillAnim.enabled = false; shownTarget = 0; fillAnim.enabled = true }
        kind = k; icon = i; percent = p; text = t
        if (p >= 0) shownTarget = Math.max(0, Math.min(100, p))
        shown = true
        hide.restart()
    }
    Timer { id: hide; interval: 1500; onTriggered: osd.shown = false }
    Connections { target: DesktopPrompts; function onOsd(k, i, p, t) { osd.show(k, i, p, t) } }
    // Changement d'espace (ADR 0044) : son nom s'affiche un instant.
    property int _desktop: Tasks.backend ? Tasks.backend.currentDesktopIndex : 0
    on_DesktopChanged: {
        const b = Tasks.backend
        if (!b || b.desktopCount < 2) return
        const n = String((b.desktopNames || [])[_desktop] || "")
        show("space", "grid", -1, n !== "" ? n : qsTr("Espace %1").arg(_desktop + 1))
    }

    Surface {
        anchors.fill: parent
        kind: Surface.Strong
        radius: height / 2
        elevation: 2
    }
    // Jauge vivante (ADR 0061) : remplissage amorti, pourcentage qui défile comme un compteur,
    // ondes du haut-parleur qui suivent le volume, soleil qui tourne avec la luminosité.
    property real shownTarget: Math.max(0, Math.min(100, percent))
    property real shownPercent: shownTarget
    onPercentChanged: shownTarget = Math.max(0, Math.min(100, percent))
    Behavior on shownPercent { id: fillAnim; NumberAnimation { duration: Theme.reduceMotion ? 0 : 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
    readonly property bool isVolume: icon === "volume" || icon === "volume-off"
    readonly property bool isBrightness: icon === "brightness" || icon === "sun"
    Row {
        anchors { fill: parent; leftMargin: Theme.space5; rightMargin: Theme.space5 }
        spacing: Theme.space3
        Item {
            width: 18; height: 18
            anchors.verticalCenter: parent.verticalCenter
            Icon {
                anchors.centerIn: parent
                name: osd.icon; color: Theme.text
                visible: !osd.isVolume || osd.percent < 0
                rotation: osd.isBrightness ? osd.shownPercent * 0.9 : 0
                scale: osd.isBrightness ? 0.85 + osd.shownPercent / 100 * 0.2 : 1
            }
            // Haut-parleur dessiné : ondes allumées selon le volume.
            Canvas {
                id: speaker
                visible: osd.isVolume && osd.percent >= 0
                anchors.fill: parent
                property real level: osd.shownPercent
                property color ink: Theme.text
                onLevelChanged: requestPaint()
                onInkChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    c.strokeStyle = ink; c.fillStyle = "transparent"; c.lineWidth = 1.6; c.lineJoin = "round"; c.lineCap = "round"
                    c.beginPath(); c.moveTo(2, 7); c.lineTo(5, 7); c.lineTo(9, 3.5); c.lineTo(9, 14.5); c.lineTo(5, 11); c.lineTo(2, 11); c.closePath(); c.stroke()
                    if (level <= 0) { c.beginPath(); c.moveTo(12, 6.5); c.lineTo(17, 11.5); c.moveTo(17, 6.5); c.lineTo(12, 11.5); c.stroke(); return }
                    c.globalAlpha = Math.min(1, 0.25 + level / 40)
                    c.beginPath(); c.arc(9, 9, 4, -0.9, 0.9); c.stroke()
                    c.globalAlpha = Math.max(0.2, Math.min(1, (level - 35) / 40))
                    c.beginPath(); c.arc(9, 9, 7.5, -0.9, 0.9); c.stroke()
                }
            }
        }
        // Jauge
        Rectangle {
            visible: osd.percent >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 18 - pctBox.width - Theme.space3 * 2
            height: 8; radius: 4
            color: Theme.surfaceActive
            Rectangle {
                height: parent.height; radius: 4
                color: osd.isBrightness ? "#F5B82E" : Theme.accent
                width: Math.max(height, parent.width * osd.shownPercent / 100)
                visible: osd.shownPercent > 0
            }
        }
        // Pourcentage en compteur : les chiffres défilent vers la nouvelle valeur.
        Item {
            id: pctBox
            visible: osd.percent >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: 46; height: 20
            clip: true
            Label {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Math.round(osd.shownPercent) + " %"
                font.weight: Font.DemiBold
                font.family: Theme.fontFamily
            }
        }
        Label {
            visible: osd.percent < 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 18 - Theme.space3
            text: osd.text
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
}
