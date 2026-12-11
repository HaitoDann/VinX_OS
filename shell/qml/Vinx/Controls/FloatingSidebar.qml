import QtQuick
import Vinx.Theme

// Fond de barre latérale « flottante » (ADR 0076) : panneau aux coins doux, décollé de 6 px des bords
// de la fenêtre, sans filet de séparation. Les boutons de fenêtre (WindowChrome.controlsLeft) se
// posent dans son coin haut gauche ; le contenu commence sous « topInset ».
Item {
    anchors.fill: parent
    z: -1
    readonly property int inset: 6
    readonly property int topInset: 46
    Rectangle {
        anchors { fill: parent; margins: parent.inset }
        radius: 10
        color: Theme.surfaceSunken
        border.width: Theme.highContrast ? 1 : 0
        border.color: Theme.border
    }
}
