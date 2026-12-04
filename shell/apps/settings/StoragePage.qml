import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Stockage (ADR 0067) : ce qui occupe le disque, et des suggestions pour faire de la
// place, chacune avec la place gagnée. On voit toujours la liste avant de mettre à la corbeille.
Column {
    id: page
    spacing: Theme.space2
    property string expanded: ""        // suggestion dépliée : downloads, duplicates, large
    property string error: ""
    readonly property var disk: { Storage.changed; return Storage.disk }
    readonly property var colors: ({ documents: "#2B7BE4", images: "#E64980", media: "#7048E8", downloads: "#0B7285", apps: "#C99A2E", system: "#8A8983" })
    onVisibleChanged: if (visible && !Storage.scanning) Storage.refresh()
    Component.onCompleted: if (visible) Storage.refresh()
    Connections { target: Storage; function onFailed(message) { page.error = message } }

    // ---------- Occupation ----------
    Rectangle {
        width: parent.width
        height: diskCol.height + Theme.space4 * 2
        radius: Theme.radiusLg
        color: Theme.surfaceGroup
        Column {
            id: diskCol
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            spacing: Theme.space2
            Item {
                width: parent.width; height: 22
                Label { text: qsTr("Disque interne"); font.weight: Font.DemiBold }
                Label {
                    anchors.right: parent.right
                    level: Label.Secondary
                    text: qsTr("%1 utilisés sur %2 · %3 libres").arg(Storage.formatSize(page.disk.used)).arg(Storage.formatSize(page.disk.total)).arg(Storage.formatSize(page.disk.free))
                }
            }
            Rectangle {
                width: parent.width; height: 14; radius: 7
                color: Theme.surfaceActive
                clip: true
                Row {
                    // Catégories connues après l'analyse ; avant, une seule barre « utilisé ».
                    Repeater {
                        model: Storage.scanned ? Storage.categories : [{ id: "system", bytes: page.disk.used }]
                        delegate: Rectangle {
                            required property var modelData
                            width: page.disk.total > 0 ? diskCol.width * modelData.bytes / page.disk.total : 0
                            height: 14
                            color: page.colors[modelData.id]
                            Behavior on width { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
            Flow {
                width: parent.width
                spacing: Theme.space3
                visible: Storage.scanned
                Repeater {
                    model: Storage.categories
                    delegate: Row {
                        required property var modelData
                        spacing: 6
                        Rectangle { width: 10; height: 10; radius: 3; color: page.colors[modelData.id]; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: modelData.name + " · " + Storage.formatSize(modelData.bytes); font.pixelSize: Theme.fsSm; level: Label.Secondary }
                    }
                }
            }
        }
    }

    Label { visible: page.error !== ""; text: page.error; color: Theme.danger; wrapMode: Text.WordWrap; width: parent.width; font.pixelSize: Theme.fsSm }
    Item {
        width: parent.width; height: 32
        Label { text: qsTr("Suggestions"); level: Label.Secondary; font.pixelSize: Theme.fsXs; anchors.bottom: parent.bottom; anchors.bottomMargin: 4 }
        Label {
            visible: Storage.scanning
            anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 4 }
            text: qsTr("Analyse du disque…"); level: Label.Tertiary; font.pixelSize: Theme.fsSm
        }
    }

    component Gain: Label { color: Theme.accentForeground; font.weight: Font.DemiBold; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }

    // ---------- Suggestions ----------
    Column {
        width: parent.width
        spacing: 0
        SettingsRow {
            title: qsTr("Vider la corbeille")
            description: Storage.trashCount ? qsTr("%n élément(s)", "", Storage.trashCount) : qsTr("La corbeille est vide.")
            Row {
                spacing: Theme.space3
                Gain { text: Storage.formatSize(Storage.trashBytes); visible: Storage.trashBytes > 0 }
                Button { text: qsTr("Vider"); variant: Button.Secondary; enabled: Storage.trashCount > 0 && !Storage.cleaning; onClicked: Storage.emptyTrash() }
            }
        }
        SettingsRow {
            title: qsTr("Téléchargements de plus de 3 mois")
            description: qsTr("%n fichier(s)", "", Storage.oldDownloads.length)
            Row {
                spacing: Theme.space3
                Gain { text: Storage.formatSize(Storage.sizeOf(Storage.oldDownloads)); visible: Storage.oldDownloads.length > 0 }
                Button { text: page.expanded === "downloads" ? qsTr("Masquer") : qsTr("Voir"); variant: Button.Secondary; enabled: Storage.oldDownloads.length > 0; onClicked: page.expanded = page.expanded === "downloads" ? "" : "downloads" }
            }
        }
        FileList { visible: page.expanded === "downloads"; items: Storage.oldDownloads; allowAll: true }
        SettingsRow {
            title: qsTr("Fichiers en double")
            description: qsTr("%n groupe(s) de fichiers identiques", "", Storage.duplicates.length)
            Row {
                spacing: Theme.space3
                Gain { text: Storage.formatSize(Storage.duplicateWaste(Storage.duplicates)); visible: Storage.duplicates.length > 0 }
                Button { text: page.expanded === "duplicates" ? qsTr("Masquer") : qsTr("Voir"); variant: Button.Secondary; enabled: Storage.duplicates.length > 0; onClicked: page.expanded = page.expanded === "duplicates" ? "" : "duplicates" }
            }
        }
        // Doublons : chaque copie est listée ; la première de chaque groupe est conservée par « Tout ».
        FileList {
            visible: page.expanded === "duplicates"
            items: { const out = []; for (const g of Storage.duplicates) g.paths.forEach((p, i) => out.push({ path: p, name: p.split("/").pop(), size: g.size, keep: i === 0, folder: p.split("/").slice(-2, -1)[0] })); return out }
            allowAll: true
            allLabel: qsTr("Garder un exemplaire de chaque")
        }
        SettingsRow {
            title: qsTr("Gros fichiers")
            description: qsTr("Plus de 500 Mo · %n fichier(s)", "", Storage.largeFiles.length)
            Row {
                spacing: Theme.space3
                Gain { text: Storage.formatSize(Storage.sizeOf(Storage.largeFiles)); visible: Storage.largeFiles.length > 0 }
                Button { text: page.expanded === "large" ? qsTr("Masquer") : qsTr("Voir"); variant: Button.Secondary; enabled: Storage.largeFiles.length > 0; onClicked: page.expanded = page.expanded === "large" ? "" : "large" }
            }
        }
        FileList { visible: page.expanded === "large"; items: Storage.largeFiles; allowAll: false }
        SettingsRow {
            title: qsTr("Paquets et applications inutilisés")
            description: qsTr("Cache d'installation, anciennes versions Flatpak")
            Row {
                spacing: Theme.space3
                Gain { text: Storage.formatSize(Storage.packagesBytes); visible: Storage.packagesBytes > 0 }
                Button { text: qsTr("Nettoyer"); variant: Button.Secondary; enabled: !Storage.cleaning; onClicked: Storage.cleanPackages() }
            }
        }
    }
    Label {
        width: parent.width; wrapMode: Text.WordWrap; level: Label.Tertiary; font.pixelSize: Theme.fsSm; topPadding: Theme.space2
        text: qsTr("Les fichiers retirés vont dans la corbeille : rien n'est perdu tant qu'elle n'est pas vidée. Une bulle vous prévient quand il reste moins de 10 % d'espace.")
    }

    // Liste dépliée : chaque fichier avec « Afficher » et « Corbeille », et un bouton pour tout retirer.
    component FileList: Rectangle {
        id: fl
        property var items: []
        property bool allowAll: false
        property string allLabel: qsTr("Tout mettre à la corbeille")
        width: page.width
        height: visible ? flCol.height + Theme.space2 * 2 : 0
        radius: Theme.radiusMd
        color: Theme.surfaceSunken
        Column {
            id: flCol
            x: Theme.space3; y: Theme.space2
            width: parent.width - Theme.space3 * 2
            Repeater {
                model: fl.items.slice(0, 40)
                delegate: Item {
                    required property var modelData
                    width: flCol.width; height: 34
                    Column {
                        anchors { left: parent.left; right: actions.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: modelData.name; elide: Text.ElideMiddle; font.pixelSize: Theme.fsSm }
                        Label { width: parent.width; text: Storage.formatSize(modelData.size) + " · " + modelData.path.split("/").slice(0, -1).join("/").replace(/^\/home\/[^/]+/, "~"); elide: Text.ElideMiddle; level: Label.Tertiary; font.pixelSize: Theme.fsXs }
                    }
                    Row {
                        id: actions
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space1
                        Button { text: qsTr("Afficher"); variant: Button.Ghost; onClicked: Storage.reveal(modelData.path) }
                        Button { text: qsTr("Corbeille"); variant: Button.Ghost; enabled: !Storage.cleaning; onClicked: Storage.trashFiles([modelData.path]) }
                    }
                }
            }
            Item {
                visible: fl.allowAll
                width: flCol.width; height: 40
                Button {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: fl.allLabel; variant: Button.Secondary; enabled: !Storage.cleaning
                    onClicked: Storage.trashFiles(fl.items.filter(i => !i.keep).map(i => i.path))
                }
            }
        }
    }
}
