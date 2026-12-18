import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Applications par défaut (ADR 0059) : sept catégories, l'application qui ouvre chacune.
Column {
    id: page
    spacing: Theme.space2
    property var cats: []
    function reload() { cats = DefaultApps.categories() }
    onVisibleChanged: if (visible) reload()
    Component.onCompleted: if (visible) reload()

    Label {
        width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
        text: qsTr("Ces applications ouvrent vos fichiers et vos liens d'un double-clic. Pour un seul fichier, utilisez « Ouvrir avec… » dans Fichiers.")
        bottomPadding: Theme.space2
    }

    Repeater {
        model: page.cats
        delegate: SettingsRow {
            id: row
            required property var modelData
            title: modelData.label
            description: modelData.apps.length === 0 ? qsTr("Aucune application installée pour ce type.") : ""
            Row {
                spacing: Theme.space2
                Image {
                    visible: !!row.modelData.current.icon
                    source: row.modelData.current.icon ? "image://theme/" + row.modelData.current.icon : ""
                    width: 22; height: 22; sourceSize: Qt.size(44, 44)
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label {
                    visible: row.modelData.apps.length === 1
                    text: row.modelData.current.name || ""
                    anchors.verticalCenter: parent.verticalCenter
                }
                Button {
                    id: pickButton
                    visible: row.modelData.apps.length > 1
                    text: (row.modelData.current.name || qsTr("Choisir")) + "  ▾"
                    onClicked: { picker.categoryId = row.modelData.id; picker.apps = row.modelData.apps; picker.model = row.modelData.apps.map(a => ({ text: a.name, checked: a.id === row.modelData.current.id })); picker.show(pickButton) }
                }
            }
        }
    }

    // Shell des terminaux (ADR 0082) : bash par défaut, VXS en option. Le changement passe par
    // vinx-admin (pkexec) et vaut pour les prochains terminaux et la prochaine connexion.
    SettingsRow {
        id: shellRow
        property string current: ""
        property bool vxsInstalled: Session.fileExists("/usr/bin/vxs")
        property bool installing: false
        property string status: ""     // résultat de « Installer VXS » (plus d'échec silencieux)
        function reload() {
            const line = Session.capture("getent", ["passwd", Session.environment("USER")]).trim()
            current = line.split(":").pop().endsWith("/vxs") ? "vxs" : "bash"
        }
        Component.onCompleted: reload()
        title: qsTr("Shell des terminaux")
        description: installing ? (DebianPackages.task || qsTr("Installation de VXS…"))
            : status !== "" ? status
            : !vxsInstalled ? qsTr("VXS, le shell sécurisé de VinX (facultatif), n'est pas installé.")
            : current === "vxs" ? qsTr("VXS est votre shell. Pour revenir en arrière, choisissez Bash.")
            : qsTr("Bash, le shell habituel. VXS : valeurs typées, permissions déclarées, annulation. À essayer d'abord dans le Terminal (menu +).")
        SegmentedControl {
            visible: shellRow.vxsInstalled
            model: ["Bash", "VXS"]
            currentIndex: shellRow.current === "vxs" ? 1 : 0
            onActivated: (i) => {
                Session.launch("pkexec", ["/usr/lib/vinx/vinx-admin", "login-shell", i === 1 ? "vxs" : "bash"])
                shellPoll.left = 30; shellPoll.start()
            }
        }
        Button {
            visible: !shellRow.vxsInstalled
            text: qsTr("Installer VXS")
            enabled: !DebianPackages.busy
            onClicked: {
                if (!DebianPackages.available) { shellRow.status = qsTr("Installation impossible : PackageKit (pkcon) est absent."); return }
                shellRow.status = ""; shellRow.installing = true
                DebianPackages.installPackages(["vxs"], "VXS")
            }
        }
        Connections {
            target: DebianPackages
            enabled: shellRow.installing
            function onFinished(success, message) {
                shellRow.installing = false
                shellRow.vxsInstalled = Session.fileExists("/usr/bin/vxs")
                shellRow.status = success && shellRow.vxsInstalled ? "" : (message !== "" ? message : qsTr("L'installation de VXS a échoué."))
                    + (success ? "" : " " + qsTr("VXS n'est peut-être pas encore publié dans le dépôt VinX."))
                shellRow.reload()
            }
        }
        Timer { id: shellPoll; property int left: 0; interval: 2000; repeat: true; onTriggered: { shellRow.reload(); if (--left <= 0) stop() } }
    }

    Menu {
        id: picker
        parent: page.Window.contentItem
        property string categoryId
        property var apps: []
        onTriggered: (i) => { open = false; DefaultApps.setCategory(categoryId, apps[i].id); page.reload() }
    }
}
