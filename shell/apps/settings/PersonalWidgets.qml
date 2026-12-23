import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Paramètres → Bureau : widgets personnels dessinés avec VinX Studio (ADR 0085).
Column {
    id: root
    readonly property int rev: Preferences.revision
    function on(key, def) { rev; return String(Preferences.value(key, def)) === "true" }

    Label { text: qsTr("Mes widgets"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; topPadding: Theme.space2; bottomPadding: Theme.space2 }
    SettingsRow {
        visible: root.on("widgets/suspended", false)
        title: qsTr("Vos widgets sont en pause")
        description: qsTr("Le bureau s'est arrêté deux fois en les affichant. Retirez le dernier ajouté, puis réactivez-les.")
        Button { text: qsTr("Réactiver"); variant: Button.Primary; onClicked: Preferences.setValue("widgets/suspended", false) }
    }
    Repeater {
        model: UserWidgets.items
        SettingsRow {
            id: line
            required property var modelData
            readonly property string key: "widgets/perso/" + modelData.name
            readonly property string no: Kit.refusal(modelData.text)
            title: modelData.title
            description: no
            Row {
                spacing: Theme.space2
                Button { text: qsTr("Modifier"); variant: Button.Ghost; onClicked: Session.launch("vinx-studio", [line.modelData.path]) }
                IconButton { iconName: "trash"; toolTip: qsTr("Mettre à la corbeille"); onClicked: UserWidgets.remove(line.modelData.name) }
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: line.no === ""
                    checked: line.no === "" && root.on(line.key, true)
                    onToggled: (c) => Preferences.setValue(line.key, c)
                    Accessible.name: line.title
                }
            }
        }
    }
    SettingsRow {
        title: UserWidgets.items.length ? qsTr("Nouveau widget") : qsTr("Aucun widget personnel")
        description: qsTr("Dessinez-le dans VinX Studio, puis « Poser sur le bureau ».")
        Button { text: qsTr("Ouvrir VinX Studio"); onClicked: Session.launch("vinx-studio", ["--new", "widget"]) }
    }
}
