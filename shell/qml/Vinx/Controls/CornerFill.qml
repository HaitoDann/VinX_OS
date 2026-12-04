import QtQuick

// Fond d'une zone qui touche un coin de la fenêtre (ADR 0069) : rectangle plein dont seuls les
// coins demandés sont arrondis (Qt 6.4 n'a pas de rayon par coin). Rayon 0 : rectangle carré.
// Usage : CornerFill { color: Theme.surfaceSunken; radius: chrome.radius; topLeft: true; bottomLeft: true }
Item {
    id: root
    anchors.fill: parent
    z: -1
    property color color
    property real radius: 0
    property bool topLeft: false
    property bool topRight: false
    property bool bottomLeft: false
    property bool bottomRight: false
    Rectangle { anchors.fill: parent; radius: root.radius; color: root.color }
    Rectangle { visible: !root.topLeft && root.radius > 0; anchors { left: parent.left; top: parent.top } width: root.radius; height: root.radius; color: root.color }
    Rectangle { visible: !root.topRight && root.radius > 0; anchors { right: parent.right; top: parent.top } width: root.radius; height: root.radius; color: root.color }
    Rectangle { visible: !root.bottomLeft && root.radius > 0; anchors { left: parent.left; bottom: parent.bottom } width: root.radius; height: root.radius; color: root.color }
    Rectangle { visible: !root.bottomRight && root.radius > 0; anchors { right: parent.right; bottom: parent.bottom } width: root.radius; height: root.radius; color: root.color }
}
