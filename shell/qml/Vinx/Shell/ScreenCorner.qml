import QtQuick
import QtQuick.Shapes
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
    // Coin dessiné en vectoriel (Shape) : toujours rendu, même quand la surface apparaît après coup
    // (un Canvas pouvait rester vide sur une surface d'abord cachée). Coin haut gauche, retourné pour les autres.
    Shape {
        anchors.fill: parent
        transform: Scale {
            origin.x: win.radius / 2; origin.y: win.radius / 2
            xScale: win.corner === 0 || win.corner === 2 ? 1 : -1
            yScale: win.corner < 2 ? 1 : -1
        }
        ShapePath {
            strokeWidth: -1
            fillColor: "#000000"
            startX: 0; startY: 0
            PathLine { x: win.radius; y: 0 }
            PathArc { x: 0; y: win.radius; radiusX: win.radius; radiusY: win.radius; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: 0 }
        }
    }
}
