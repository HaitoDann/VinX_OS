import QtQuick
import Vinx.Theme
import Vinx.Controls

// Choix parmi des options courtes, sur plusieurs lignes si besoin : [{ v, t }].
Flow {
    id: chips
    property var options: []
    property string value
    signal chosen(string value)
    width: parent ? parent.width : 200
    spacing: Theme.space1
    Repeater {
        model: chips.options
        Rectangle {
            id: chip
            required property var modelData
            readonly property bool on: chips.value === modelData.v
            width: label.implicitWidth + Theme.space3 * 2; height: 28
            radius: Theme.radiusSm
            color: on ? Theme.accent : area.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
            border.width: activeFocus ? 2 : 0; border.color: Theme.accentForeground
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton; Accessible.name: modelData.t; Accessible.checked: on
            Keys.onSpacePressed: chips.chosen(modelData.v)
            Keys.onReturnPressed: chips.chosen(modelData.v)
            Label { id: label; anchors.centerIn: parent; text: chip.modelData.t; font.pixelSize: Theme.fsSm; font.weight: chip.on ? Font.DemiBold : Font.Normal; color: chip.on ? Theme.accentText : Theme.text }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: chips.chosen(chip.modelData.v) }
        }
    }
}
