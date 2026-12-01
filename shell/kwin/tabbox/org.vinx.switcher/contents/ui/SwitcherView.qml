import QtQuick
import Vinx.Theme
import Vinx.Controls

// Sélecteur de fenêtres VinX (Alt+Tab, ADR 0061) : bande d'aperçus en verre, cadre d'accent qui
// glisse avec un léger rebond vers la fenêtre choisie, bande qui défile s'il y a beaucoup de fenêtres.
// Vue sans dépendance à KWin (testée avec un modèle d'exemple) : l'aperçu est fourni par « thumbnail ».
Item {
    id: view
    property var model                       // rôles : caption, windowId, icon (facultatif)
    property int currentIndex: 0
    property Component thumbnail             // aperçu d'une fenêtre : propriété « windowId » fournie
    property int maxWidth: 1200
    readonly property int cardWidth: 200
    readonly property int cardHeight: 150
    readonly property int count: model ? (model.count !== undefined ? model.count : model.length) : 0
    signal activated(int index)

    implicitWidth: Math.min(maxWidth, Math.max(1, count) * (cardWidth + Theme.space3) + Theme.space4 * 2 - Theme.space3)
    implicitHeight: cardHeight + 30 + Theme.space4 * 2

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusXl
        color: Theme.surfaceGlassStrong
        border.width: 1; border.color: Theme.border
    }

    ListView {
        id: strip
        anchors { fill: parent; margins: Theme.space4 }
        orientation: ListView.Horizontal
        spacing: Theme.space3
        clip: true
        interactive: false
        model: view.model
        currentIndex: view.currentIndex
        // Le cadre suit la carte choisie avec un rebond (animation propre, pas celle de ListView).
        highlightFollowsCurrentItem: false
        preferredHighlightBegin: width / 2 - view.cardWidth / 2
        preferredHighlightEnd: width / 2 + view.cardWidth / 2
        highlightRangeMode: ListView.ApplyRange
        // Cadre d'accent : glisse avec un rebond d'une carte à l'autre.
        // (ListView donne au surlignage la taille de la carte : le cadre n'entoure que l'aperçu.)
        highlight: Item {
            z: 2
            x: strip.currentItem ? strip.currentItem.x : 0
            width: view.cardWidth; height: strip.height
            Behavior on x { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
            Rectangle {
                width: parent.width; height: view.cardHeight - 26
                radius: Theme.radiusLg
                color: "transparent"
                border.width: 3; border.color: Theme.accent
            }
        }
        delegate: Item {
            id: card
            required property int index
            required property var model
            width: view.cardWidth; height: strip.height
            readonly property string caption: model.caption !== undefined ? model.caption : (model.modelData ? model.modelData.caption : "")
            Rectangle {
                id: frame
                width: parent.width; height: view.cardHeight - 26
                radius: Theme.radiusLg
                color: Theme.surfaceWindow
                border.width: 1; border.color: Theme.border
                clip: true
                Loader {
                    anchors { fill: parent; margins: 6 }
                    sourceComponent: view.thumbnail
                    property var windowId: card.model.windowId
                    property int itemIndex: card.index
                }
                scale: card.index === view.currentIndex ? 1 : 0.95
                Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 200; easing.type: Easing.OutCubic } }
            }
            Label {
                anchors { top: frame.bottom; topMargin: 8; left: parent.left; right: parent.right }
                horizontalAlignment: Text.AlignHCenter
                text: card.caption
                elide: Text.ElideMiddle
                font.weight: card.index === view.currentIndex ? Font.DemiBold : Font.Normal
                font.pixelSize: Theme.fsSm
            }
            MouseArea { anchors.fill: parent; onClicked: view.activated(card.index) }
        }
    }
}
