import QtQuick
import Vinx.Theme
import Vinx.Controls

// Aperçu : remplace un composant que le Studio n'exécute pas sans accord.
Rectangle {
    property string name
    implicitWidth: label.implicitWidth + Theme.space3 * 2
    implicitHeight: 32
    radius: Theme.radiusSm
    color: Theme.surfaceSunken
    border.width: 1; border.color: Theme.borderStrong
    Label { id: label; anchors.centerIn: parent; text: qsTr("Code : %1").arg(parent.name); level: Label.Secondary; font.pixelSize: Theme.fsSm }
}
