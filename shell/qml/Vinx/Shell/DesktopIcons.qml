import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Icônes du bureau (ADR 0048) : contenu du dossier « Bureau », en colonnes depuis le coin haut droit.
// Double-clic : ouvrir ; clic droit : ouvrir, extraire ou compresser, corbeille (ADR 0067).
Item {
    id: root
    property var entries: []
    property string selected: ""
    readonly property int cell: 92
    function refresh() { const e = Session.desktopEntries(); if (JSON.stringify(e) !== JSON.stringify(entries)) entries = e }
    Component.onCompleted: refresh()
    Timer { interval: 2500; running: root.visible; repeat: true; onTriggered: root.refresh() }

    Grid {
        anchors { top: parent.top; right: parent.right; topMargin: 40 + Theme.space4; rightMargin: Theme.space4 }
        flow: Grid.TopToBottom
        layoutDirection: Qt.RightToLeft
        rows: Math.max(1, Math.floor((root.height - 40 - 140) / root.cell))
        rowSpacing: 4; columnSpacing: 4
        Repeater {
            model: root.entries
            Rectangle {
                id: tile
                required property var modelData
                width: root.cell - 4; height: root.cell - 4
                radius: Theme.radiusMd
                color: root.selected === modelData.path ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                     : mouse.containsMouse ? Qt.rgba(1, 1, 1, Theme.dark ? 0.08 : 0.45) : "transparent"
                // Icônes « Plat VinX » des dossiers et types de fichiers (ADR 0055).
                FileTypeIcon {
                    id: ico
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 }
                    size: 48
                    fileName: tile.modelData.name
                    isDir: tile.modelData.isDir
                }
                Text {
                    anchors { top: ico.bottom; topMargin: 4; left: parent.left; right: parent.right; margins: 4 }
                    text: tile.modelData.name
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                    font.family: Theme.fontFamily; font.pixelSize: Theme.fsXs
                    color: Theme.text
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (m) => {
                        root.selected = tile.modelData.path
                        if (m.button === Qt.RightButton) {
                            const p = tile.mapToItem(null, m.x, m.y)
                            ShellState.openDesktopItemMenu(Qt.rect(p.x, p.y, 1, 1), tile.modelData,
                                                           Window.window && Window.window.screen ? Window.window.screen.name : "")
                        }
                    }
                    onDoubleClicked: { root.selected = ""; Session.launch("xdg-open", [tile.modelData.path]) }
                }
                Accessible.role: Accessible.Button
                Accessible.name: tile.modelData.name
            }
        }
    }
}
