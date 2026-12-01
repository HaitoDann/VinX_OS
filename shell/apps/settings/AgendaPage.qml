import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Agenda (ADR 0060) : agendas abonnés par leur adresse iCal, en lecture seule.
Column {
    id: page
    spacing: Theme.space2
    property string error: ""

    Label {
        width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
        text: qsTr("Vos rendez-vous s'affichent sous le calendrier (clic sur l'horloge) et dans le widget « Prochains rendez-vous ». Ajoutez votre agenda Google, Nextcloud ou Outlook avec son adresse iCal (lecture seule) ; les rendez-vous ajoutés depuis la barre restent sur cet ordinateur.")
        bottomPadding: Theme.space2
    }
    Label { text: qsTr("AGENDAS ABONNÉS"); level: Label.Secondary; font.pixelSize: Theme.fsXs; font.letterSpacing: 0.8; height: 24; verticalAlignment: Text.AlignBottom }
    Label { visible: Agenda.sources.length === 0; text: qsTr("Aucun agenda abonné."); level: Label.Tertiary }
    Repeater {
        model: Agenda.sources
        delegate: SettingsRow {
            required property var modelData
            title: modelData.name
            description: modelData.error ? modelData.error : qsTr("%n rendez-vous", "", modelData.count)
            Row {
                spacing: Theme.space2
                Rectangle { width: 12; height: 12; radius: 6; color: modelData.color; anchors.verticalCenter: parent.verticalCenter }
                Button { text: qsTr("Retirer"); variant: Button.Secondary; onClicked: Agenda.removeSource(modelData.url) }
            }
        }
    }

    Label { text: qsTr("AJOUTER UN AGENDA"); level: Label.Secondary; font.pixelSize: Theme.fsXs; font.letterSpacing: 0.8; height: 32; verticalAlignment: Text.AlignBottom }
    component Field: Rectangle {
        property alias input: inp
        property string placeholder
        width: parent.width; height: 34; radius: Theme.radiusMd
        color: Theme.surfaceWindow
        border.width: inp.activeFocus ? 2 : 1
        border.color: inp.activeFocus ? Theme.accent : Theme.border
        TextInput {
            id: inp
            anchors { left: parent.left; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
            color: Theme.text; selectByMouse: true; clip: true
        }
        Label { visible: inp.text === ""; text: parent.placeholder; level: Label.Tertiary; anchors { left: inp.left; verticalCenter: parent.verticalCenter } }
    }
    Field { id: nameField; placeholder: qsTr("Nom (ex. Agenda Google)") }
    Field { id: urlField; placeholder: qsTr("Adresse iCal (https://… ou webcal://…)") }
    Row {
        spacing: Theme.space3
        Button {
            text: qsTr("Ajouter"); variant: Button.Primary
            onClicked: {
                if (Agenda.addSource(nameField.input.text, urlField.input.text)) { nameField.input.text = ""; urlField.input.text = ""; page.error = "" }
                else page.error = qsTr("Adresse non reconnue : elle commence par https:// ou webcal://.")
            }
        }
        Label { visible: page.error !== ""; text: page.error; color: Theme.danger; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Theme.fsSm }
    }
    Label {
        width: parent.width; wrapMode: Text.WordWrap; level: Label.Tertiary; font.pixelSize: Theme.fsSm; topPadding: Theme.space3
        text: qsTr("Où trouver l'adresse : Google Agenda → Paramètres de l'agenda → « Adresse secrète au format iCal » ; Nextcloud → Agenda → « Copier le lien d'abonnement » ; Outlook → Paramètres → Calendriers partagés → « Publier ».")
    }
}
