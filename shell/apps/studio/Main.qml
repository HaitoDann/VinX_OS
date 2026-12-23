import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell
import QtQuick.Dialogs
import Vinx.Studio  // types C++ du module (StudioFile), import explicite requis avant Qt 6.5
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// VinX Studio (ADR 0084) : dessiner une page de Paramètres ou un widget avec les composants VinX.
// Le fichier QML est la seule source de vérité : le dessin, la vue QML et un autre programme
// (Claude, un éditeur) modifient le même texte.
Window {
    readonly property bool integratedTitle: String(Preferences.value("windows/integratedTitle", true)) !== "false"
    flags: integratedTitle ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window
    id: win
    width: 1220; height: 780
    minimumWidth: 940; minimumHeight: 560
    visible: true
    title: qsTr("VinX Studio")
    color: Theme.surfaceWindow
    AppearanceSync {}

    property string file: ""                 // fichier donné en argument
    property string start: "page"            // nouveau document au démarrage : page | widget
    property string view: "both"             // design | both | code
    property bool diskConflict: false
    property string notice: ""
    property var pending: null               // action en attente de « enregistrer ? »
    readonly property string fileName: StudioFile.path === "" ? (project.kind === "widget" ? qsTr("Nouveau widget") : qsTr("Nouvelle page")) : StudioFile.path.split("/").pop()

    Project { id: project; objectName: "studioProject" }
    readonly property alias document: project
    Component.onCompleted: {
        if (file === "" || !openFile(Qt.resolvedUrl("file://" + encodeURI(file).replace(/#/g, "%23").replace(/\?/g, "%3F")))) fresh(start === "widget" ? "widget" : "page")
    }

    // ---------- Fichier ----------
    function fresh(kind) { placedName = ""; StudioFile.close(); diskConflict = false; project.load(Kit.template(kind), false); project.savedText = project.text }
    function openFile(url) {
        if (!StudioFile.open(url)) { notice = qsTr("Impossible d'ouvrir ce fichier : %1").arg(StudioFile.error); return false }
        notice = ""; diskConflict = false
        // Ouvert depuis le dossier des widgets (Paramètres → Bureau → Modifier) : c'est déjà le sien.
        const own = UserWidgets.items.find(w => w.path === StudioFile.path)
        placedName = own ? own.name : ""; placedText = own ? own.text : ""
        project.load(StudioFile.text(), true)
        return true
    }
    function write(url) {
        if (!StudioFile.save(url, project.text)) { notice = qsTr("Impossible d'enregistrer : %1").arg(StudioFile.error); return }
        notice = ""; diskConflict = false
        project.savedText = project.text
        const next = pending
        pending = null
        if (next) next()
    }
    function save() {
        codeView.flush()
        if (StudioFile.path === "") { saveDialog.open(); return }
        if (StudioFile.changedOnDisk() || diskConflict) { diskConflict = true; return }
        write("file://" + encodeURI(StudioFile.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
    }
    // Exécute l'action, après avoir proposé d'enregistrer s'il y a des changements.
    function guarded(action) {
        codeView.flush()
        if (project.dirty) { pending = action; ask.show(fileLabel) } else action()
    }
    property bool closing: false
    onClosing: (e) => {
        codeView.flush()
        if (!project.dirty || closing) return
        e.accepted = false
        guarded(() => { closing = true; win.close() })
    }
    Connections {
        target: StudioFile
        function onChangedElsewhere() {
            codeView.flush()
            if (project.dirty) { win.diskConflict = true; return }
            project.receive(StudioFile.text())
            project.savedText = project.text
            win.notice = ""
        }
    }
    function reloadFromDisk() { diskConflict = false; project.receive(StudioFile.text()); project.savedText = project.text }
    FileDialog {
        id: openDialog
        title: qsTr("Ouvrir un écran QML")
        nameFilters: [qsTr("Fichiers QML (*.qml)")]
        onAccepted: win.openFile(selectedFile)
    }
    FileDialog {
        id: saveDialog
        title: qsTr("Enregistrer l'écran")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "qml"
        nameFilters: [qsTr("Fichiers QML (*.qml)")]
        onAccepted: win.write(selectedFile)
        onRejected: win.pending = null
    }

    // ---------- Poser sur le bureau (ADR 0085) ----------
    property string placedName: ""           // widget posé depuis ce document : le reposer le met à jour
    property string placedText: ""
    readonly property string widgetName: project.doc && project.kind === "widget" ? UserWidgets.nameFor(Kit.identifier(project.doc)) : ""
    function place(replace) {
        codeView.flush()
        const no = project.error ? "" : widgetName === "" ? qsTr("Donnez un identifiant au widget (Propriétés de la racine).") : Kit.refusal(project.text)
        if (project.error || stage.buildError !== "") return      // déjà expliqué par un bandeau
        if (no !== "") { notice = no; return }
        if (!replace && placedName !== widgetName && UserWidgets.exists(widgetName)) { askReplace.show(placeButton); return }
        if (!UserWidgets.install(widgetName, project.text)) { notice = qsTr("Impossible de poser ce widget sur le bureau."); return }
        notice = ""
        Preferences.setValue("widgets/perso/" + widgetName, true)
        placedName = widgetName; placedText = project.text
    }

    // ---------- Clavier ----------
    Shortcut { sequences: [StandardKey.Save]; onActivated: win.save() }
    Shortcut { sequences: [StandardKey.Open]; onActivated: win.guarded(win.browse) }
    Shortcut { sequences: [StandardKey.New]; onActivated: newMenu.show(newButton) }
    Shortcut { sequences: ["Ctrl+Z"]; onActivated: { codeView.flush(); project.undo() } }
    Shortcut { sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]; onActivated: { codeView.flush(); project.redo() } }
    Shortcut { sequences: ["Ctrl+D"]; onActivated: project.duplicate() }
    Shortcut { sequences: ["Alt+Up"]; onActivated: project.moveBy(-1) }
    Shortcut { sequences: ["Alt+Down"]; onActivated: project.moveBy(1) }
    function browse() { openDialog.currentFolder = StudioFile.folder(); openDialog.open() }

    Item {
        id: body
        anchors.fill: parent
        focus: true
        // Suppr ne vaut que hors des champs de saisie (qui gardent la touche pour eux).
        Keys.onDeletePressed: project.removeSelected()
        Keys.onEscapePressed: if (project.path.length) project.path = project.path.slice(0, -1)

        // ---------- Barre latérale : composants et structure ----------
        Item {
            id: sidebar
            width: 224
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
            FloatingSidebar { id: floating }
            Label { id: sideTitle; text: qsTr("Studio"); font.pixelSize: Theme.fsXl; font.weight: Font.DemiBold; height: 40; x: Theme.space3 + Theme.space2; y: floating.topInset - 4 }
            ComponentList {
                id: palette
                anchors { top: sideTitle.bottom; bottom: structureTitle.top; left: parent.left; right: parent.right; leftMargin: Theme.space3 + 2; rightMargin: Theme.space3 + 2 }
                available: !project.error && win.view !== "code" && stage.editing
                onDragMoved: (c, x, y) => {
                    const p = body.mapFromItem(null, x, y)
                    ghost.component = c; ghost.x = p.x + 10; ghost.y = p.y + 8
                    stage.dragOver(c.type, x, y)
                }
                onDropped: (c) => { ghost.component = null; stage.dropNew(c.type); body.forceActiveFocus() }
                onCanceled: { ghost.component = null; stage.drop = null }
                onChosen: (c) => project.add(c.type)
            }
            Label { id: structureTitle; anchors { bottom: structure.top; left: palette.left } text: qsTr("Structure"); level: Label.Tertiary; font.pixelSize: Theme.fsXs; height: 28; leftPadding: Theme.space2 }
            Structure {
                id: structure
                project: project
                anchors { bottom: parent.bottom; left: palette.left; right: palette.right; bottomMargin: Theme.space4 }
                height: Math.min(contentHeight, parent.height * 0.34)
                Keys.onDeletePressed: project.removeSelected()
            }
        }

        // ---------- Barre du haut ----------
        Item {
            id: toolbar
            anchors { left: sidebar.right; right: parent.right; top: parent.top; leftMargin: Theme.space2 }
            height: 48
            Column {
                id: fileLabel
                anchors { left: parent.left; leftMargin: Theme.space2; right: tools.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                Label { width: parent.width; text: win.fileName + (project.dirty ? " •" : ""); font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                Label { width: parent.width; text: project.dirty ? qsTr("Non enregistré") : StudioFile.path === "" ? qsTr("Brouillon") : qsTr("Enregistré, suivi en direct"); level: Label.Secondary; font.pixelSize: Theme.fsXs }
            }
            Row {
                id: tools
                anchors { right: parent.right; rightMargin: chrome.visible ? chrome.controlsWidth + Theme.space2 : Theme.space4; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                IconButton { iconName: "history"; flat: true; toolTip: qsTr("Annuler"); enabled: project.undoStack.length > 0; opacity: enabled ? 1 : 0.35; onClicked: { codeView.flush(); project.undo() } }
                IconButton { iconName: "restart"; flat: true; toolTip: qsTr("Rétablir"); enabled: project.redoStack.length > 0; opacity: enabled ? 1 : 0.35; onClicked: project.redo() }
                SegmentedControl {
                    model: [qsTr("Dessin"), qsTr("Les deux"), qsTr("QML")]
                    readonly property var ids: ["design", "both", "code"]
                    Component.onCompleted: currentIndex = Math.max(0, ids.indexOf(win.view))
                    onActivated: (i) => win.view = ids[i]
                }
                SegmentedControl {
                    id: mode
                    model: [qsTr("Dessiner"), qsTr("Essayer")]
                    enabled: win.view !== "code"; opacity: enabled ? 1 : 0.4
                }
                Button { id: newButton; text: qsTr("Nouveau"); onClicked: newMenu.toggle(newButton) }
                Button { text: qsTr("Ouvrir"); onClicked: win.guarded(win.browse) }
                Button { id: claudeButton; text: qsTr("Claude"); onClicked: claude.toggle(claudeButton) }
                Button { text: qsTr("Enregistrer"); variant: Button.Primary; onClicked: win.save() }
            }
        }

        // ---------- Bandeaux ----------
        Column {
            id: strips
            anchors { top: toolbar.bottom; left: toolbar.left; right: inspector.left }
            Strip { visible: win.notice !== ""; danger: true; text: win.notice; action: qsTr("Fermer"); onAccepted: win.notice = "" }
            Strip {
                visible: win.diskConflict
                text: qsTr("Ce fichier a été modifié par un autre programme, et vous avez des changements non enregistrés.")
                action: qsTr("Charger l'autre version"); otherAction: qsTr("Garder la mienne")
                onAccepted: win.reloadFromDisk()
                onOtherAccepted: win.write("file://" + encodeURI(StudioFile.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
            }
            Strip {
                visible: !!project.error; danger: true
                text: project.error ? qsTr("Ligne %1 : %2. L'aperçu montre la dernière version lisible.").arg(project.error.line).arg(project.error.message) : ""
            }
            Strip { visible: !project.error && stage.buildError !== ""; danger: true; text: qsTr("Qt refuse cet écran : %1").arg(stage.buildError) }
            Strip {
                visible: !project.error && project.code.length > 0 && !project.codeAllowed
                text: qsTr("Ce fichier contient du code (%1). L'aperçu ne l'exécute pas ; ne l'autorisez que si vous savez d'où il vient.").arg(project.code.slice(0, 3).map(c => c.what).join(", ") + (project.code.length > 3 ? "…" : ""))
                action: qsTr("Exécuter le code"); onAccepted: project.codeAllowed = true
            }
        }

        // ---------- Aperçu et QML ----------
        Stage {
            id: stage
            objectName: "studioStage"
            project: project
            editing: mode.currentIndex === 0
            visible: win.view !== "code"
            anchors { left: toolbar.left; right: inspector.left; top: strips.bottom; bottom: win.view === "both" ? codeView.top : parent.bottom }
            clip: true
            onActivated: body.forceActiveFocus()
        }
        Row {
            visible: stage.visible && project.kind === "widget"
            anchors { right: stage.right; bottom: stage.bottom; margins: Theme.space4 }
            spacing: Theme.space3
            readonly property bool placed: win.placedName !== "" && win.placedName === win.widgetName
            Rectangle {
                visible: parent.placed && win.placedText === project.text
                width: placedLabel.implicitWidth + Theme.space3 * 2; height: 28; radius: Theme.radiusSm
                color: Theme.surfaceWindow
                Label { id: placedLabel; anchors.centerIn: parent; text: qsTr("Sur le bureau"); color: Theme.accentForeground; font.weight: Font.Medium }
            }
            Rectangle {
                width: placeButton.width; height: placeButton.height; radius: Theme.radiusSm
                color: Theme.surfaceWindow
                visible: !(parent.placed && win.placedText === project.text)
                Button { id: placeButton; text: parent.parent.placed ? qsTr("Mettre à jour sur le bureau") : qsTr("Poser sur le bureau"); iconName: "monitor"; onClicked: win.place(false) }
            }
        }
        CodeView {
            id: codeView
            project: project
            visible: win.view !== "design"
            anchors { left: toolbar.left; right: inspector.left; bottom: parent.bottom; bottomMargin: 1 }
            height: win.view === "code" ? parent.height - strips.y - strips.height : Math.round(parent.height * 0.36)
        }
        Rectangle { visible: win.view === "both"; anchors { left: codeView.left; right: codeView.right; top: codeView.top } height: 1; color: Theme.border }

        // ---------- Propriétés ----------
        Inspector {
            id: inspector
            project: project
            icons: StudioFile.icons
            width: 276
            anchors { right: parent.right; top: toolbar.bottom; bottom: parent.bottom; bottomMargin: 6 }
        }
        Rectangle { anchors { left: inspector.left; top: inspector.top; bottom: inspector.bottom } width: 1; color: Theme.border }

        // Composant en cours de glisser.
        Rectangle {
            id: ghost
            property var component: null
            visible: component !== null
            width: ghostRow.implicitWidth + Theme.space3 * 2; height: 30
            radius: Theme.radiusSm; color: Theme.accent; z: 900
            Row {
                id: ghostRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Icon { name: ghost.component ? ghost.component.icon : ""; width: 16; height: 16; color: Theme.accentText; anchors.verticalCenter: parent.verticalCenter }
                Label { text: ghost.component ? ghost.component.name : ""; color: Theme.accentText; font.weight: Font.Medium }
            }
        }
    }

    WindowChrome { id: chrome; roundContent: String(Preferences.value("windows/roundedCorners", true)) !== "false"; visible: win.integratedTitle }

    // ---------- Panneaux ----------
    Item {
        anchors.fill: parent
        z: 1001
        Menu {
            id: newMenu
            opaque: true
            model: [{ text: qsTr("Page de Paramètres"), iconName: "list", kind: "page" }, { text: qsTr("Widget du bureau"), iconName: "grid", kind: "widget" }]
            onTriggered: (i, entry) => win.guarded(() => win.fresh(entry.kind))
            onClosed: body.forceActiveFocus()
        }
        Popover {
            id: ask
            opaque: true
            padding: Theme.space4
            onClosed: if (!saveDialog.visible) win.pending = null
            Column {
                spacing: Theme.space3
                Label { text: qsTr("Enregistrer les changements ?"); font.weight: Font.DemiBold; font.pixelSize: Theme.fsLg }
                Label { width: 320; wrapMode: Text.WordWrap; level: Label.Secondary; text: qsTr("Sinon, les changements de « %1 » seront perdus.").arg(win.fileName) }
                Row {
                    spacing: Theme.space2
                    Button { text: qsTr("Enregistrer"); variant: Button.Primary; onClicked: { const next = win.pending; ask.close(); win.pending = next; win.save() } }
                    Button { text: qsTr("Ne pas enregistrer"); onClicked: { const next = win.pending; ask.close(); if (next) next() } }
                    Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: ask.close() }
                }
            }
        }
        Popover {
            id: askReplace
            opaque: true
            align: Popover.End
            padding: Theme.space4
            Column {
                spacing: Theme.space3
                Label { text: qsTr("Remplacer le widget « %1 » ?").arg(win.widgetName); font.weight: Font.DemiBold; font.pixelSize: Theme.fsLg }
                Label { width: 320; wrapMode: Text.WordWrap; level: Label.Secondary; text: qsTr("Un widget du bureau porte déjà cet identifiant. Pour garder les deux, changez l'identifiant de celui-ci.") }
                Row {
                    spacing: Theme.space2
                    Button { text: qsTr("Remplacer"); variant: Button.Primary; onClicked: { askReplace.close(); win.place(true) } }
                    Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: askReplace.close() }
                }
            }
        }
        ClaudePanel { id: claude; project: project; onClosed: body.forceActiveFocus(); onOpenChanged: if (open) codeView.flush() }
    }
}
