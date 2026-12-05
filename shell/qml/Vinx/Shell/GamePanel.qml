import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Superposition de jeu (Méta+G, ADR 0073) : son, capture, températures, manettes, Mode Jeu.
// Ne lit que ce que le système expose : pas de compteur d'images/s (il faudrait un outil
// injecté dans le jeu, comme MangoHud, que VinX n'installe pas).
FocusScope {
    id: panel
    width: 560
    height: content.height
    signal done()
    property var temps: ({ cpu: -1, gpu: -1 })
    function reset() { temps = Gaming.temperatures(); Gaming.refresh(); forceActiveFocus() }
    Timer { running: ShellState.openPanel === "game"; interval: 2000; repeat: true; onTriggered: panel.temps = Gaming.temperatures() }
    Keys.onEscapePressed: done()

    component Stat: Rectangle {
        property string value
        property string label
        width: (parent.width - Theme.space2) / 2; height: 58; radius: Theme.radiusMd
        color: Theme.surfaceHover
        Column {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            Label { text: parent.parent.value; font.pixelSize: 20; font.weight: Font.Bold }
            Label { text: parent.parent.label; level: Label.Secondary; font.pixelSize: Theme.fsXs }
        }
    }

    Column {
        id: content
        width: parent.width
        spacing: Theme.space3
        Row {
            spacing: Theme.space2
            Icon { name: "gamepad"; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
            Label { text: qsTr("Jeu"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: ShellState.gaming ? qsTr("Mode Jeu actif : bulles en pause") : qsTr("Mode Jeu inactif")
                level: Label.Secondary; font.pixelSize: Theme.fsSm
            }
        }
        Row {
            width: parent.width
            spacing: Theme.space4
            // Colonne gauche : son et capture.
            Column {
                width: (parent.width - Theme.space4) / 2
                spacing: Theme.space2
                Label { text: qsTr("Son"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
                Row {
                    spacing: Theme.space2
                    Icon { name: Audio.muted ? "volume-off" : "volume"; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                    Slider { width: 200; value: Audio.muted ? 0 : Audio.volume; onMoved: (v) => Audio.volume = v; anchors.verticalCenter: parent.verticalCenter }
                }
                Label { text: qsTr("Capture"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm; topPadding: Theme.space2 }
                Row {
                    spacing: Theme.space2
                    Button { text: qsTr("Capture d'écran"); variant: Button.Primary; onClicked: { panel.done(); Session.launch("vinx-screenshot", ["--full"]) } }
                    Button { text: qsTr("Enregistrer"); onClicked: { panel.done(); Session.launch("vinx-screenshot", ["--record"]) } }
                }
            }
            // Colonne droite : températures et manettes.
            Column {
                width: (parent.width - Theme.space4) / 2
                spacing: Theme.space2
                Label { text: qsTr("Températures"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm }
                Flow {
                    width: parent.width; spacing: Theme.space2
                    Stat { value: panel.temps.cpu >= 0 ? panel.temps.cpu + " °C" : "—"; label: qsTr("processeur") }
                    Stat { value: panel.temps.gpu >= 0 ? panel.temps.gpu + " °C" : "—"; label: qsTr("carte graphique") }
                }
                Label { text: qsTr("Manettes"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm; topPadding: Theme.space2 }
                Label { visible: Gaming.gamepads.length === 0; text: qsTr("Aucune manette branchée"); level: Label.Tertiary; font.pixelSize: Theme.fsSm }
                Repeater {
                    model: Gaming.gamepads
                    Rectangle {
                        required property var modelData
                        width: parent.width; height: 34; radius: Theme.radiusMd
                        color: Theme.surfaceHover
                        Label { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; elide: Text.ElideRight; text: modelData.name; font.pixelSize: Theme.fsSm }
                        Label {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.battery >= 0 ? modelData.battery + " %" + (modelData.charging ? " ⚡" : "") : qsTr("filaire")
                            color: Theme.accentForeground; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm
                        }
                    }
                }
            }
        }
        Label {
            text: qsTr("Méta+G ou Échap pour revenir au jeu · Réglages : Paramètres → Jeux")
            level: Label.Tertiary; font.pixelSize: Theme.fsXs
        }
    }
}
