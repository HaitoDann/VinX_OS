import QtQuick
import Vinx.Theme
import Vinx.Controls

// Aperçu en mode Dessiner : zone de dépôt visible d'un conteneur vide.
Rectangle {
    implicitWidth: label.implicitWidth + Theme.space3 * 2
    implicitHeight: 32
    radius: Theme.radiusSm
    color: Theme.surfaceHover
    Label { id: label; anchors.centerIn: parent; text: qsTr("Déposer un composant ici"); level: Label.Secondary; font.pixelSize: Theme.fsSm }
}
