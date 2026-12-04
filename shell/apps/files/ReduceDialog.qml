import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Files

// Réduire ou convertir des images (ADR 0067) : copies à côté des originaux, jamais modifiés.
// thenMail : ouvert depuis « Envoyer par e-mail » (photos lourdes) ; le message part avec les copies.
Rectangle {
    id: root
    property var urls: []
    property bool thenMail: false
    property var otherUrls: []          // fichiers non-images joints au message
    readonly property var sizes: [1920, 1280, 800]
    readonly property var formats: ["", "jpg", "png", "webp"]
    function ask(urls, mail, others) {
        root.urls = urls; root.thenMail = !!mail; root.otherUrls = others || []
        visible = true
        okButton.forceActiveFocus()
    }
    function run() {
        visible = false
        FileOps.reduceImages(urls, sizes[sizeSeg.currentIndex], formats[formatSeg.currentIndex])
    }

    visible: false
    anchors.fill: parent
    color: "#66000000"
    z: 200
    MouseArea { anchors.fill: parent }
    Keys.onEscapePressed: visible = false

    Surface {
        anchors.centerIn: parent
        width: 480
        height: col.height + Theme.space5 * 2
        radius: Theme.radiusLg
        Column {
            id: col
            x: Theme.space5; y: Theme.space5
            width: parent.width - Theme.space5 * 2
            spacing: Theme.space3
            Label {
                text: root.thenMail ? qsTr("Réduire les photos avant l'envoi ?") : qsTr("Réduire %n image(s)", "", root.urls.length)
                font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
                text: root.thenMail
                      ? qsTr("Ces photos pèsent %1 : c'est souvent trop pour un e-mail. Des copies réduites seront jointes ; les originaux ne changent pas.").arg(FileOps.formatSize(FileOps.totalSize(root.urls)))
                      : qsTr("Des copies sont créées à côté (« -réduite ») ; les originaux ne changent pas. Taille actuelle : %1.").arg(FileOps.formatSize(FileOps.totalSize(root.urls)))
            }
            ListRow {
                width: parent.width
                title: qsTr("Taille")
                description: qsTr("Le côté le plus long, en pixels")
                SegmentedControl { id: sizeSeg; model: [qsTr("Envoi · 1920"), "1280", "800"] }
            }
            ListRow {
                width: parent.width
                title: qsTr("Format")
                SegmentedControl { id: formatSeg; model: [qsTr("Garder"), "JPG", "PNG", "WebP"] }
            }
            Item {
                width: parent.width; height: 36
                Row {
                    anchors.right: parent.right
                    spacing: Theme.space2
                    Button {
                        visible: root.thenMail
                        text: qsTr("Envoyer les originaux"); variant: Button.Ghost
                        onClicked: { root.visible = false; FileOps.sendByEmail(root.urls.concat(root.otherUrls)) }
                    }
                    Button { visible: !root.thenMail; text: qsTr("Annuler"); variant: Button.Ghost; onClicked: root.visible = false }
                    Button { id: okButton; text: root.thenMail ? qsTr("Réduire et envoyer") : qsTr("Créer les copies"); variant: Button.Primary; onClicked: root.run() }
                }
            }
        }
    }
}
