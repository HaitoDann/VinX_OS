import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Studio  // types C++ du module (StudioFile), import explicite requis avant Qt 6.5
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Travailler avec Claude sans compte ni clé dans VinX : la demande part par le presse-papiers, et la
// réponse revient de même, ou directement dans le fichier que le Studio suit.
Popover {
    id: panel
    required property var project
    property string result: ""
    property bool failed: false
    align: Popover.End
    opaque: true
    padding: Theme.space4
    onOpenChanged: if (open) result = ""

    function paste() {
        const t = Kit.fromAnswer(StudioFile.clipboard())
        try { Doc.parse(t) } catch (e) {
            if (e.line === undefined) throw e
            failed = true
            result = qsTr("Le presse-papiers ne contient pas d'écran QML lisible (ligne %1 : %2).").arg(e.line).arg(e.message)
            return
        }
        project.receive(t)
        close()
    }

    Column {
        width: 360
        spacing: Theme.space3
        Label { text: qsTr("Créer ou modifier avec Claude"); font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold }
        Field { id: wish; multiline: true; height: 84; label: qsTr("Votre demande"); placeholder: qsTr("Ex. : ajoute un réglage pour la taille du texte") }
        Row {
            spacing: Theme.space2
            Button {
                text: qsTr("Copier la demande"); variant: Button.Primary
                onClicked: {
                    StudioFile.copy(Kit.request(wish.input.text.trim(), StudioFile.path, panel.project.text, StudioFile.icons))
                    panel.failed = false
                    panel.result = qsTr("Copié. Collez-la dans Claude, puis copiez sa réponse et revenez ici.")
                }
            }
            Button { text: qsTr("Coller la réponse"); onClicked: panel.paste() }
        }
        Label { visible: panel.result !== ""; width: parent.width; wrapMode: Text.WordWrap; text: panel.result; color: panel.failed ? Theme.danger : Theme.accentForeground }
        Label {
            width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
            text: StudioFile.path === ""
                  ? qsTr("La demande contient l'écran actuel et la liste des composants VinX. Enregistrez le fichier pour que Claude Code puisse aussi le modifier directement.")
                  : qsTr("La demande contient l'écran actuel et la liste des composants VinX. Claude Code peut aussi modifier le fichier : l'aperçu suit en direct.")
        }
    }
}
