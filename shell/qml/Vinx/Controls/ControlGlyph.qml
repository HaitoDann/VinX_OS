import QtQuick
import QtQuick.Shapes
import Vinx.Theme

// Icône du centre de contrôle (ADR 0075) : les réglages fusionnés en un seul signe.
// L'arc (son), le Wi-Fi au centre, quatre points (Bluetooth, Concentration, Apparence, Paramètres).
// Dessinée dans une boîte de 100 × 100, mise à l'échelle.
Item {
    id: root
    property color color: Theme.text
    property bool wifiOn: true
    implicitWidth: 18; implicitHeight: 18

    Shape {
        width: 100; height: 100
        scale: root.width / 100
        transformOrigin: Item.TopLeft
        layer.enabled: true; layer.samples: 4
        ShapePath {   // arc
            strokeColor: root.color; strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: 18; startY: 70
            PathArc { x: 82; y: 70; radiusX: 40; radiusY: 40; useLargeArc: true }
        }
        ShapePath {   // Wi-Fi
            strokeWidth: 0; strokeColor: "transparent"
            fillColor: Qt.rgba(root.color.r, root.color.g, root.color.b, root.wifiOn ? 1 : 0.35)
            PathSvg { path: "M50 66l11-12a16 16 0 0 0-22 0zM28 42a31 31 0 0 1 44 0l-7 7.5a21 21 0 0 0-30 0z" }
        }
    }
    Repeater {
        model: [[25, 88], [41, 95], [59, 95], [75, 88]]
        Rectangle {
            required property var modelData
            width: root.width * 0.1; height: width; radius: width / 2
            x: root.width * modelData[0] / 100 - width / 2
            y: root.height * modelData[1] / 100 - height / 2
            color: root.color
        }
    }
}
