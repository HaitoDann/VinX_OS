import QtQuick
import Vinx.Theme
import Vinx.System

// Coin d'écran arrondi (ADR 0061) : quart de cercle noir dans un angle de l'écran, au-dessus de tout,
// sans recevoir de clic. vinx-shell en place quatre par écran (Paramètres → Apparence).
Window {
    id: win
    property int corner: 0                 // 0 haut gauche, 1 haut droite, 2 bas gauche, 3 bas droite
    readonly property int radius: 14
    // Lu par vinx-shell, qui affiche ou cache la surface (configurée en layer-shell avant d'apparaître).
    readonly property bool wanted: Preferences.revision >= 0 && String(Preferences.value("appearance/roundCorners", true)) !== "false"
    width: radius; height: radius
    color: "transparent"
    visible: false
    title: "vinx-corner"
    Canvas {
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d"), r = win.radius
            c.reset()
            c.fillStyle = "#000000"
            // Carré noir dont on retire le disque centré sur l'angle opposé à celui de l'écran.
            const left = win.corner === 0 || win.corner === 2, top = win.corner < 2
            c.fillRect(0, 0, r, r)
            c.globalCompositeOperation = "destination-out"
            c.beginPath()
            c.arc(left ? r : 0, top ? r : 0, r, 0, 2 * Math.PI)
            c.fill()
        }
    }
}
