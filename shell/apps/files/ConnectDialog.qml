import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Files

// « Se connecter à un serveur… » (ADR 0059) : adresse (smb, sftp, ftp, WebDAV…), puis, si le serveur
// le demande, utilisateur et mot de passe. Les adresses utilisées sont retenues (pas les mots de passe).
Rectangle {
    id: root
    property string uri: ""          // adresse en cours (mode mot de passe)
    property string error: ""
    readonly property bool askCredentials: uri !== ""
    function openNew() { uri = ""; error = ""; address.text = recent().length ? recent()[0] : ""; show(address) }
    function askFor(u, message) { uri = u; error = message; user.text = decodeURIComponent(new URL(u).username || ""); password.text = ""; show(user.text ? password : user) }
    function show(field) { visible = true; field.forceActiveFocus(); field.selectAll() }
    function recent() { try { return JSON.parse(Preferences.value("files/servers", "[]")) } catch (e) { return [] } }
    function remember(a) { Preferences.setValue("files/servers", JSON.stringify([a].concat(recent().filter(x => x !== a)).slice(0, 5))) }
    function submit() {
        if (askCredentials) {
            let u = FileOps.normalizeAddress(uri.replace(/\/\/[^@/]*@/, "//"), user.text)
            if (!u || password.text === "") return
            visible = false
            FileOps.mountRemote(u, password.text, domain.text)
            password.text = ""
            return
        }
        const u = FileOps.normalizeAddress(address.text, "")
        if (!u) { error = qsTr("Adresse non reconnue. Exemples : nas.local/partage, smb://nas/photos, sftp://serveur"); return }
        remember(address.text.trim())
        visible = false
        FileOps.mountRemote(u)
    }
    visible: false
    anchors.fill: parent
    color: "#66000000"
    z: 200
    MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    Keys.onEscapePressed: visible = false

    component Field: Rectangle {
        property alias input: inp
        property alias text: inp.text
        property string placeholder
        function forceActiveFocus() { inp.forceActiveFocus() }
        function selectAll() { inp.selectAll() }
        width: parent.width; height: 34; radius: Theme.radiusMd
        color: Theme.surfaceWindow
        border.width: inp.activeFocus ? 2 : 1
        border.color: inp.activeFocus ? Theme.accent : Theme.border
        TextInput {
            id: inp
            anchors { left: parent.left; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
            color: Theme.text; selectByMouse: true; clip: true
            onAccepted: root.submit()
        }
        Label { visible: inp.text === ""; text: parent.placeholder; level: Label.Tertiary; anchors { left: inp.left; verticalCenter: parent.verticalCenter } }
    }

    Surface {
        anchors.centerIn: parent
        width: 420
        height: col.height + Theme.space5 * 2
        radius: Theme.radiusLg
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: Theme.space5; y: Theme.space5
            width: parent.width - Theme.space5 * 2
            spacing: Theme.space2
            Label {
                text: root.askCredentials ? qsTr("Connexion à %1").arg(new URL(root.uri || "smb://x").host) : qsTr("Se connecter à un serveur")
                font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight
            }
            Label {
                text: root.askCredentials ? qsTr("Ce serveur demande un nom d'utilisateur et un mot de passe.")
                                          : qsTr("Partage Windows ou NAS, serveur SFTP, FTP ou WebDAV.")
                level: Label.Secondary; wrapMode: Text.WordWrap; width: parent.width
            }
            Field { id: address; visible: !root.askCredentials; placeholder: "nas.local/partage" }
            Flow {
                visible: !root.askCredentials && root.visible && root.recent().length > 0
                width: parent.width; spacing: Theme.space1
                Repeater {
                    model: root.visible ? root.recent() : []
                    delegate: Rectangle {
                        required property string modelData
                        height: 26; width: recentLabel.implicitWidth + Theme.space3 * 2; radius: 13
                        color: recentMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceSunken
                        Label { id: recentLabel; text: modelData; font.pixelSize: Theme.fsSm; anchors.centerIn: parent }
                        MouseArea { id: recentMouse; anchors.fill: parent; hoverEnabled: true; onClicked: address.text = modelData }
                    }
                }
            }
            Field { id: user; visible: root.askCredentials; placeholder: qsTr("Nom d'utilisateur") }
            Field { id: password; visible: root.askCredentials; placeholder: qsTr("Mot de passe"); input.echoMode: TextInput.Password }
            Field { id: domain; visible: root.askCredentials && root.uri.startsWith("smb:"); placeholder: qsTr("Domaine (facultatif)") }
            Label { visible: root.error !== ""; text: root.error; color: Theme.danger; wrapMode: Text.WordWrap; width: parent.width; font.pixelSize: Theme.fsSm }
            Item {
                width: parent.width; height: 36
                Row {
                    anchors.right: parent.right
                    spacing: Theme.space2
                    Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: root.visible = false }
                    Button { text: qsTr("Se connecter"); variant: Button.Primary; onClicked: root.submit() }
                }
            }
        }
    }
}
