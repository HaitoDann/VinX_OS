import QtQuick
import Vinx.Theme

// Couche plein écran transparente qui accueille les panneaux de la barre.
// Visible uniquement quand un panneau est ouvert ; un clic hors panneau le ferme.
Window {
    color: "transparent"
    // Un exemplaire par écran : ne s'affiche que sur l'écran du panneau demandé
    // (l'écran principal si la demande ne vient d'aucun écran, ex. touche Méta).
    property bool isPrimary: true
    visible: ShellState.openPanel !== ""
             && (ShellState.screenName === "" ? isPrimary : !!screen && ShellState.screenName === screen.name)
    title: "vinx-panels"
    // Effet verre (ADR 0061) : zone floutée par KWin (panneau ouvert), lue par vinx-shell.
    property bool glass: Theme.glass
    property rect blurRect: Qt.rect(0, 0, 0, 0)
    property var blurOwner: null
    Panels { anchors.fill: parent }
}
