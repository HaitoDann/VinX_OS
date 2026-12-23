import QtQuick
import Vinx.Theme
import Vinx.Controls

// Champ de saisie de l'inspecteur. « edited » à chaque frappe, « committed » à la validation.
Rectangle {
    id: field
    property string value
    property string placeholder
    property string label
    property bool multiline: false
    property bool number: false
    signal edited(string text)
    signal committed(string text)

    readonly property Item input: multiline ? area : line
    onValueChanged: if (input.text !== value) input.text = value
    Component.onCompleted: input.text = value

    width: parent ? parent.width : 200
    height: multiline ? Math.max(64, area.contentHeight + 14) : 32
    radius: Theme.radiusSm
    color: Theme.surfaceGlassStrong
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Theme.accent : Theme.borderStrong

    TextInput {
        id: line
        visible: !field.multiline
        anchors { left: parent.left; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
        font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
        selectByMouse: true; clip: true; activeFocusOnTab: visible
        inputMethodHints: field.number ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
        Accessible.name: field.label
        onTextEdited: field.edited(text)
        onEditingFinished: field.committed(text)
    }
    TextEdit {
        id: area
        visible: field.multiline
        anchors { fill: parent; margins: 7 }
        font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
        selectByMouse: true; wrapMode: TextEdit.Wrap; activeFocusOnTab: visible
        Accessible.name: field.label
        onTextChanged: if (activeFocus) field.edited(text)
    }
    Label { anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Theme.space2; rightMargin: Theme.space2 } height: 32; visible: field.input.text === ""; text: field.placeholder; level: Label.Tertiary }
}
