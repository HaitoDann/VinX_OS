import QtQuick
import Vinx.Theme

// Fond de barre latérale « flottante » (ADR 0076) : panneau aux coins doux, décollé de 6 px des bords
// de la fenêtre, sans filet de séparation. Les boutons de fenêtre sont à droite (ADR 0077) : le
// contenu commence presque en haut, sous « topInset ».
Item {
    anchors.fill: parent
    z: -1
    readonly property int inset: 6
    readonly property int topInset: 18
    Rectangle {
        anchors { fill: parent; margins: parent.inset }
        radius: 10
        color: Theme.surfaceSunken
        border.width: Theme.highContrast ? 1 : 0
        border.color: Theme.border
    }
}
