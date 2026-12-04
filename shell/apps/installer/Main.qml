import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell

// Installer (ADR 0063, maquette A) : petite fenêtre ouverte par un double-clic sur un .deb, une
// AppImage ou un .flatpakref. Présente l'application (icône, nom, version, éditeur, provenance),
// prévient quand elle ne vient pas du Store, propose la version du Store si elle existe, installe
// avec une jauge, puis propose de l'ouvrir ou de la garder dans le dock.
Window {
    // En-tête intégré (ADR 0064) : pas de barre de titre KWin ; pastilles et déplacement dans la fenêtre.
    // Paramètres → Apparence permet de revenir à la barre de titre classique (windows/integratedTitle).
    readonly property bool integratedTitle: String(Preferences.value("windows/integratedTitle", true)) !== "false"
    flags: integratedTitle ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window
    id: win
    width: 520
    height: Math.max(260, page.implicitHeight + Theme.space5 * 2)
    minimumWidth: 460
    visible: true
    title: qsTr("Installer une application")
    color: Theme.surfaceWindow
    AppearanceSync {}

    property string file: ""
    readonly property var info: LocalApps.info
    readonly property string kind: info.kind || ""
    readonly property string state: LocalApps.state
    readonly property string appName: info.name || info.fileName || ""
    readonly property bool unsupported: file === "" || kind === "" || info.exists === false || info.broken === true

    Component.onCompleted: if (file !== "") LocalApps.inspect(file)
    // Captures (VINX_INSTALLER_AUTO=1) : installe dès la fin de l'examen, pour voir l'écran « terminé ».
    Connections {
        target: LocalApps
        enabled: Session.environment("VINX_INSTALLER_AUTO") === "1"
        function onInfoChanged() { if (!LocalApps.inspecting && LocalApps.state === "" && !win.unsupported) LocalApps.install() }
    }

    // Libellé du bouton principal selon le fichier et ce qui est déjà installé.
    readonly property string primaryText: kind === "appimage"
        ? (info.action === "added" ? qsTr("Ouvrir") : qsTr("Ajouter aux applications"))
        : info.action === "update" ? qsTr("Mettre à jour")
        : info.action === "reinstall" ? qsTr("Réinstaller")
        : info.action === "downgrade" ? qsTr("Revenir à cette version") : qsTr("Installer")
    readonly property string typeText: kind === "deb" ? qsTr("Paquet Debian · .deb")
        : kind === "appimage" ? qsTr("AppImage") : kind === "flatpakref" ? qsTr("Flatpak") : ""
    // Couleur de la tuile quand le fichier n'a pas d'icône : stable pour un même nom.
    function tintFor(name) {
        let h = 0
        for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 360
        return Qt.hsla(h / 360, 0.45, 0.48, 1)
    }

    Column {
        id: page
        x: Theme.space5; y: Theme.space5
        width: parent.width - Theme.space5 * 2
        spacing: Theme.space4

        // ---------- Fichier illisible ou non pris en charge ----------
        Column {
            visible: win.unsupported && !LocalApps.inspecting
            width: parent.width
            spacing: Theme.space3
            Label { text: qsTr("Ce fichier ne peut pas être installé"); font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
                text: win.file === "" ? qsTr("Ouvrez un paquet .deb, une AppImage ou un fichier .flatpakref depuis Fichiers.")
                    : win.info.exists === false ? qsTr("Le fichier est introuvable : il a peut-être été déplacé.")
                    : qsTr("Le fichier est abîmé ou n'est pas une application. Téléchargez-le à nouveau.")
            }
            Button { anchors.right: parent.right; text: qsTr("Fermer"); onClicked: Qt.quit() }
        }

        // ---------- Présentation ----------
        Row {
            visible: !win.unsupported
            width: parent.width
            spacing: Theme.space4
            Item {
                width: 76; height: 76
                Image {
                    id: logo
                    anchors.fill: parent
                    source: win.info.iconUrl || ""
                    sourceSize: Qt.size(152, 152)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: status === Image.Ready
                }
                AppIcon {
                    anchors.fill: parent
                    size: 76
                    visible: logo.status !== Image.Ready
                    iconName: "install"
                    tint: win.tintFor(win.appName)
                }
            }
            Column {
                width: parent.width - 76 - Theme.space4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Label {
                    objectName: "installerName"
                    width: parent.width; elide: Text.ElideRight
                    text: LocalApps.inspecting && !win.info.name ? qsTr("Lecture du fichier…") : win.appName
                    font.pixelSize: Theme.fsXl; font.weight: Font.DemiBold
                }
                Label {
                    width: parent.width; elide: Text.ElideRight; level: Label.Secondary
                    visible: text !== ""
                    text: win.info.summary || ""
                }
                Row {
                    spacing: 6
                    topPadding: 4
                    Repeater {
                        model: [win.typeText, win.info.size || ""].filter(t => t !== "")
                        Rectangle {
                            required property string modelData
                            width: chip.implicitWidth + 18; height: 22; radius: 11
                            color: Theme.surfaceSunken
                            Label { id: chip; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.fsXs; level: Label.Secondary }
                        }
                    }
                }
            }
        }

        // ---------- Détails ----------
        Grid {
            visible: !win.unsupported && win.state !== "done"
            columns: 2
            columnSpacing: Theme.space3
            rowSpacing: Theme.space1 + 2
            readonly property var rows: {
                const r = []
                const i = win.info
                if (i.version) r.push([qsTr("Version"), i.installedVersion && i.installedVersion !== i.version
                                       ? qsTr("%1 (installée : %2)").arg(i.version).arg(i.installedVersion) : i.version])
                if (i.publisher) r.push([qsTr("Éditeur"), i.publisher])
                r.push([qsTr("Provenance"), i.fromDownloads ? qsTr("Téléchargé depuis Internet") : qsTr("Fichier de cet ordinateur")])
                r.push([qsTr("Mises à jour"), win.kind === "deb" ? qsTr("Avec le système, si l'éditeur le prévoit")
                        : win.kind === "flatpakref" ? qsTr("Automatiques, comme le Store") : qsTr("Sur le site de l'éditeur")])
                if (win.kind === "appimage") r.push([qsTr("Emplacement"), qsTr("Dossier Applications de votre dossier personnel")])
                return r
            }
            Repeater {
                model: parent.rows.length * 2
                Label {
                    required property int index
                    readonly property var row: parent.rows[Math.floor(index / 2)]
                    width: index % 2 === 0 ? 120 : page.width - 120 - Theme.space3
                    wrapMode: Text.WordWrap
                    level: index % 2 === 0 ? Label.Secondary : Label.Primary
                    text: row ? row[index % 2] : ""
                }
            }
        }

        // Composants ajoutés en plus (.deb)
        Label {
            visible: !win.unsupported && win.state === "" && (win.info.extras || []).length > 0
            width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
            text: qsTr("%n composant(s) nécessaire(s) seront ajoutés.", "", (win.info.extras || []).length)
        }

        // ---------- Avertissements ----------
        Notice {
            visible: !win.unsupported && win.info.compatible === false
            tone: "danger"
            text: qsTr("Ce fichier est fait pour un autre type de processeur (%1) : il ne peut pas fonctionner sur cet ordinateur.").arg(win.info.arch || "")
        }
        Notice {
            visible: !win.unsupported && win.info.depsProblem === true && win.info.compatible !== false && win.state === ""
            tone: "danger"
            text: qsTr("Des composants nécessaires à cette application sont introuvables : elle est sans doute faite pour une autre version de Debian.")
        }
        // Version du Store (Flathub) : proposée en premier.
        Rectangle {
            visible: !win.unsupported && !!win.info.alternative && win.state === ""
            width: parent.width
            height: altRow.implicitHeight + Theme.space3 * 2
            radius: Theme.radiusMd
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
            Row {
                id: altRow
                x: Theme.space3; y: Theme.space3
                width: parent.width - Theme.space3 * 2
                spacing: Theme.space3
                Icon { name: "shield"; color: Theme.accentForeground; anchors.verticalCenter: parent.verticalCenter }
                Label {
                    width: parent.width - 24 - storeBtn.width - Theme.space3 * 2
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.WordWrap; font.pixelSize: Theme.fsSm
                    text: qsTr("%1 existe aussi dans le Store : isolé du reste du système et mis à jour tout seul.").arg(win.info.alternative ? win.info.alternative.name : "")
                }
                Button {
                    id: storeBtn
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Voir dans le Store")
                    onClicked: { Session.launch("vinx-store", ["--search", win.info.alternative.name]); Qt.quit() }
                }
            }
        }
        Notice {
            visible: !win.unsupported && win.state === "" && win.info.compatible !== false && win.kind !== "flatpakref"
            tone: "warning"
            text: win.kind === "appimage"
                ? qsTr("Cette application ne vient pas du Store et n'est pas isolée. Ajoutez-la seulement si vous faites confiance à son éditeur.")
                : qsTr("Cette application ne vient pas du Store. Installez-la seulement si vous faites confiance à son éditeur : elle aura accès à tout l'ordinateur.")
        }

        // ---------- Installation en cours ----------
        Column {
            visible: win.state === "working"
            width: parent.width
            spacing: Theme.space2
            Label { text: qsTr("Installation de %1…").arg(win.appName); font.weight: Font.DemiBold }
            Rectangle {
                width: parent.width; height: 8; radius: 4
                color: Theme.surfaceSunken
                clip: true
                Rectangle {
                    height: parent.height; radius: 4
                    color: Theme.accent
                    width: LocalApps.progress >= 0 ? parent.width * LocalApps.progress / 100 : parent.width * 0.3
                    x: LocalApps.progress >= 0 ? 0 : (parent.width - width) * pulse.value
                    Behavior on width { NumberAnimation { duration: 200 } }
                }
                // Avancement inconnu : barre qui va et vient.
                QtObject { id: pulse; property real value: 0 }
                SequentialAnimation {
                    running: win.state === "working" && LocalApps.progress < 0
                    loops: Animation.Infinite
                    NumberAnimation { target: pulse; property: "value"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: pulse; property: "value"; from: 1; to: 0; duration: 900; easing.type: Easing.InOutQuad }
                }
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
                text: win.kind === "deb" ? qsTr("Une fenêtre va vous demander le mot de passe administrateur.")
                    : LocalApps.progress >= 0 ? qsTr("%1 %").arg(LocalApps.progress) : ""
            }
        }

        // ---------- Terminé ----------
        Column {
            visible: win.state === "done"
            width: parent.width
            spacing: Theme.space2
            Row {
                spacing: Theme.space2
                Rectangle {
                    width: 28; height: 28; radius: 14; color: Theme.accent
                    Icon { anchors.centerIn: parent; name: "check"; width: 16; height: 16; color: Theme.accentText }
                }
                Label { anchors.verticalCenter: parent.verticalCenter; text: LocalApps.message; font.weight: Font.DemiBold }
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
                text: qsTr("Elle est dans le lanceur. Pour la retirer : Store → Installées.")
            }
        }
        Notice {
            visible: win.state === "failed"
            tone: "danger"
            text: LocalApps.message
        }

        // ---------- Boutons ----------
        Row {
            visible: !win.unsupported
            anchors.right: parent.right
            spacing: Theme.space2
            Button {
                visible: win.state !== "working"
                text: win.state === "done" ? qsTr("Fermer") : qsTr("Annuler")
                onClicked: Qt.quit()
            }
            Button {
                visible: win.kind === "appimage" && win.state === "" && win.info.action !== "added"
                text: qsTr("Ouvrir sans l'ajouter")
                onClicked: if (LocalApps.openOnce()) Qt.quit()
            }
            Button {
                visible: win.state === "done" && LocalApps.installedDesktopId !== ""
                text: qsTr("Garder dans le dock")
                onClicked: { LocalApps.pinInstalled(); enabled = false; text = qsTr("Dans le dock") }
            }
            Button {
                objectName: "installerPrimary"
                visible: win.state !== "working"
                variant: Button.Primary
                enabled: !LocalApps.inspecting && win.info.compatible !== false && !(win.info.depsProblem === true && win.state === "")
                text: win.state === "done" ? qsTr("Ouvrir") : win.state === "failed" ? qsTr("Réessayer") : win.primaryText
                onClicked: {
                    if (win.state === "done") { if (LocalApps.launchInstalled()) Qt.quit() }
                    else if (win.kind === "appimage" && win.info.action === "added") { if (LocalApps.openOnce()) Qt.quit() }
                    else LocalApps.install()
                }
            }
        }
    }

    // Bandeau d'avertissement (orange) ou d'erreur (rouge).
    component Notice: Rectangle {
        property string tone: "warning"
        property alias text: noticeText.text
        width: page.width
        height: noticeText.implicitHeight + Theme.space3 * 2
        radius: Theme.radiusMd
        color: Qt.rgba(c.r, c.g, c.b, Theme.dark ? 0.18 : 0.12)
        border.width: 1
        border.color: Qt.rgba(c.r, c.g, c.b, 0.45)
        readonly property color c: tone === "danger" ? Theme.danger : Theme.warning
        Icon {
            id: noticeIcon
            x: Theme.space3; y: Theme.space3
            name: "info"; width: 18; height: 18
            color: Theme.text
        }
        Label {
            id: noticeText
            x: Theme.space3 * 2 + 18; y: Theme.space3
            width: parent.width - x - Theme.space3
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.fsSm
        }
    }
    WindowChrome { id: chrome; roundContent: String(Preferences.value("windows/roundedCorners", true)) !== "false"; visible: parent.Window.window ? parent.Window.window.integratedTitle : true }
}
