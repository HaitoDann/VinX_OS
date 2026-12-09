import QtQuick
import Vinx.Theme
import Vinx.Controls

// Fond « VinX Logo » dessiné en direct (ADR 0021) : grille de points et logo à la couleur d'accent.
// Même composition que branding/wallpaper/vinx-logo-*.svg (espace de dessin 3840 × 2160, recadré
// pour remplir l'écran). Le changement d'accent se fait en fondu enchaîné.
Rectangle {
    id: root
    property bool dark: Theme.dark
    property color logoColor: Theme.logo

    readonly property real unit: Math.max(width / 3840, height / 2160)
    readonly property real originX: (width - 3840 * unit) / 2
    readonly property real originY: (height - 2160 * unit) / 2

    color: dark ? "#121413" : "#EEF2F0"
    Behavior on color { ColorAnimation { duration: Theme.durSlow } }

    // Halo (ADR 0074) : lumière douce à la couleur d'accent derrière le logo, et un reflet froid en haut à
    // gauche ; donne de la profondeur au fond sans le charger.
    Canvas {
        id: halo
        anchors.fill: parent
        readonly property color tint: root.logoColor
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const glow = (cx, cy, r, color, a) => {
                const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r)
                g.addColorStop(0, Qt.rgba(color.r, color.g, color.b, a))
                g.addColorStop(1, Qt.rgba(color.r, color.g, color.b, 0))
                ctx.fillStyle = g
                ctx.fillRect(0, 0, width, height)
            }
            const u = root.unit
            // Sphères de lumière (ADR 0074) : accent derrière le logo, bleu en haut à gauche, accent discret en bas.
            glow(root.originX + 2590 * u, root.originY + 1180 * u, 1500 * u, tint, root.dark ? 0.28 : 0.42)
            glow(root.originX + 500 * u, root.originY + 150 * u, 1300 * u, Qt.rgba(0.298, 0.545, 0.902, 1), root.dark ? 0.16 : 0.24)
            glow(root.originX + 900 * u, root.originY + 2100 * u, 900 * u, tint, root.dark ? 0.12 : 0.18)
        }
    }

    Canvas {
        id: dots
        anchors.fill: parent
        readonly property color dotColor: root.dark ? "#262A28" : "#D3DCD8"   // points plus légers (ADR 0064)
        onDotColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = dotColor
            const step = 72 * root.unit, r = Math.max(1, 3 * root.unit)
            const x0 = root.originX + 6 * root.unit, y0 = root.originY + 6 * root.unit
            ctx.beginPath()
            for (let y = y0 - Math.ceil(y0 / step) * step; y < height + step; y += step)
                for (let x = x0 - Math.ceil(x0 / step) * step; x < width + step; x += step) {
                    ctx.moveTo(x + r, y)
                    ctx.arc(x, y, r, 0, 2 * Math.PI)
                }
            ctx.fill()
        }
    }

    Item {
        id: logo
        x: root.originX + 1680 * root.unit
        y: root.originY + 510 * root.unit
        width: 1024 * 1.8164 * root.unit
        height: 735 * 1.8164 * root.unit
        // Fond adouci (ADR 0064) : logo un peu plus petit et un peu moins opaque, centré au même endroit.
        scale: 0.88
        opacity: 0.85
        // Couleur précédente, qui s'efface au-dessus de la nouvelle.
        Icon { id: current; anchors.fill: parent; name: "vinx"; color: root.logoColor }
        Icon { id: previous; anchors.fill: parent; name: "vinx"; opacity: 0; visible: opacity > 0 }
    }
    property color _shown
    Component.onCompleted: _shown = logoColor
    onLogoColorChanged: {
        previous.color = _shown
        _shown = logoColor
        fade.restart()
    }
    NumberAnimation { id: fade; target: previous; property: "opacity"; from: 1; to: 0; duration: Theme.durSlow * 2 }
}
