import QtQuick
import Vinx.Theme
import Vinx.Controls

// Bandeau d'information au-dessus de l'aperçu, avec un ou deux boutons.
Rectangle {
    id: strip
    property string text
    property bool danger: false
    property string action
    property string otherAction
    signal accepted()
    signal otherAccepted()
    width: parent ? parent.width : 400
    height: visible ? Math.max(40, label.implicitHeight + Theme.space3 * 2) : 0
    color: danger ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.14) : Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.18)
    Label {
        id: label
        anchors { left: parent.left; leftMargin: Theme.space4; right: buttons.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
        text: strip.text; wrapMode: Text.WordWrap; elide: Text.ElideNone
        Accessible.role: Accessible.AlertMessage
    }
    Row {
        id: buttons
        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
        spacing: Theme.space2
        Button { visible: strip.otherAction !== ""; text: strip.otherAction; onClicked: strip.otherAccepted() }
        Button { visible: strip.action !== ""; text: strip.action; onClicked: strip.accepted() }
    }
}
