import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Demande d'association Bluetooth (ADR 0062) : remplace les fenêtres de bluedevil (KDE).
// Ouverte par l'agent VinX (Bluetooth.request) au centre de l'écran, comme la boîte d'extinction :
// code à confirmer, code à taper sur un clavier, code à saisir, appareil qui demande à s'associer
// ou à se connecter. Fermer la boîte = refuser.
Popover {
    id: dlg
    objectName: "bluetoothPairDialog"
    edge: Popover.Below
    align: Popover.Center
    padding: Theme.space5

    readonly property var req: Bluetooth.request
    readonly property string type: req.type || ""
    readonly property string name: req.name || qsTr("Appareil Bluetooth")
    readonly property string code: req.code || ""
    property bool answered: false

    function answer(accept, value, always) {
        answered = true
        Bluetooth.answerRequest(accept, value || "", always || false)
        close()
    }
    onOpenChanged: {
        if (open) { answered = false; field.text = ""; if (type === "passkey") field.forceActiveFocus() }
        else if (!answered && type !== "") Bluetooth.answerRequest(false, "", false)
    }

    Column {
        width: 380
        spacing: Theme.space4

        // Appareil
        Column {
            width: parent.width
            spacing: Theme.space2
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 56; height: 56; radius: 28
                color: Theme.accent
                Icon {
                    anchors.centerIn: parent
                    name: dlg.req.kind === "audio" ? "music" : dlg.req.kind === "input" ? "keyboard"
                        : dlg.req.kind === "phone" ? "phone" : "bluetooth"
                    color: Theme.accentText
                }
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold
                elide: Text.ElideRight
                text: dlg.name
            }
            Label {
                objectName: "bluetoothPairMessage"
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                level: Label.Secondary
                text: dlg.type === "confirm" ? qsTr("Vérifiez que ce code s'affiche aussi sur l'appareil.")
                    : dlg.type === "display" ? qsTr("Tapez ce code sur le clavier, puis appuyez sur Entrée.")
                    : dlg.type === "passkey" ? qsTr("Saisissez le code affiché sur l'appareil.")
                    : dlg.type === "authorize" ? qsTr("Cet appareil demande à s'associer à l'ordinateur.")
                    : dlg.type === "service" ? qsTr("Cet appareil demande à se connecter à l'ordinateur.") : ""
            }
        }

        // Code : six chiffres en deux groupes ; ceux déjà tapés sur le clavier passent en couleur d'accent.
        Row {
            visible: dlg.code !== "" && (dlg.type === "confirm" || dlg.type === "display")
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Repeater {
                model: dlg.code.length
                // Espace plus large entre les deux groupes de trois chiffres.
                Item {
                    required property int index
                    readonly property bool typed: dlg.type === "display" && index < (dlg.req.entered || 0)
                    width: 40 + (index === 2 && dlg.code.length === 6 ? 10 : 0); height: 52
                    Rectangle {
                        width: 40; height: 52; radius: Theme.radiusSm
                        color: parent.typed ? Theme.accent : Theme.surfaceSunken
                        border.width: 1; border.color: parent.typed ? Theme.accent : Theme.border
                        Label {
                            anchors.centerIn: parent
                            text: dlg.code.charAt(parent.parent.index)
                            font.pixelSize: 26; font.weight: Font.DemiBold
                            color: parent.parent.typed ? Theme.accentText : Theme.text
                        }
                    }
                }
            }
        }

        // Code à saisir (l'appareil l'affiche)
        Rectangle {
            visible: dlg.type === "passkey"
            anchors.horizontalCenter: parent.horizontalCenter
            width: 200; height: 44; radius: Theme.radiusSm
            color: Theme.surfaceSunken
            border.width: field.activeFocus ? 2 : 1
            border.color: field.activeFocus ? Theme.accentForeground : Theme.border
            TextInput {
                id: field
                anchors.fill: parent
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; font.pixelSize: 22; font.letterSpacing: 4
                maximumLength: 6
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,6}/ }
                Accessible.name: qsTr("Code d'association")
                onAccepted: if (text.length === 6) dlg.answer(true, text)
                Keys.onEscapePressed: dlg.answer(false)
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space2
            Button {
                text: dlg.type === "display" ? qsTr("Annuler") : qsTr("Refuser")
                onClicked: dlg.answer(false)
            }
            Button {
                visible: dlg.type === "service"
                text: qsTr("Toujours autoriser")
                onClicked: dlg.answer(true, "", true)
            }
            Button {
                visible: dlg.type !== "display"
                variant: Button.Primary
                enabled: dlg.type !== "passkey" || field.text.length === 6
                text: dlg.type === "service" ? qsTr("Autoriser") : qsTr("Associer")
                onClicked: dlg.answer(true, field.text)
            }
        }
    }
}
