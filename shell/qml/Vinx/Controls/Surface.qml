import QtQuick
import Vinx.Theme

// Matériau du shell (barre, dock, menus, panneaux) : forme biseautée VinX.
// Le flou d'arrière-plan est fourni par KWin (effet « blur ») sur les surfaces du shell ;
// la surface ne dessine que sa teinte, sa bordure et son ombre.
Item {
    id: root
    enum Kind { Glass, Strong, Window, Sunken }
    property int kind: Surface.Glass
    property int elevation: 1
    property real radius: Theme.radiusLg
    // Couleur de bordure imposée (ex. notification critique) ; sinon celle du matériau.
    property alias edgeProgress: shape.edgeProgress
    property color borderColor: kind === Surface.Strong ? Theme.borderStrong : Theme.border
    readonly property color baseColor: kind === Surface.Strong ? Theme.surfaceGlassStrong
         : kind === Surface.Window ? Theme.surfaceWindow
         : kind === Surface.Sunken ? Theme.surfaceSunken : Theme.surfaceGlass
    // Effet verre (ADR 0061) : barre, dock, menus et bulles laissent deviner ce qui est derrière.
    // opaque : panneau ouvert dans une fenêtre d'application, où KWin ne floute rien derrière lui.
    property bool opaque: false
    readonly property bool glassy: Theme.glass && !opaque && (kind === Surface.Glass || kind === Surface.Strong)
    readonly property color color: glassy ? Qt.rgba(baseColor.r, baseColor.g, baseColor.b, Theme.highContrast ? 0.9 : kind === Surface.Strong ? (Theme.dark ? 0.74 : 0.78) : (Theme.dark ? 0.5 : 0.55)) : baseColor

    Elevation { anchors.fill: parent; radius: Theme.radiusXs; level: root.elevation }
    Bevel {
        id: shape
        anchors.fill: parent
        cut: root.radius
        color: root.color
        borderWidth: 1
        borderColor: root.borderColor
    }
}
