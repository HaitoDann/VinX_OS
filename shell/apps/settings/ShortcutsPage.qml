import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Clavier : raccourcis modifiables (ADR 0060). Clic sur un raccourci, puis la
// nouvelle combinaison ; Échap annule, Retour arrière désactive. Conflit signalé avant d'enregistrer.
Column {
    id: page
    spacing: 0
    property string editing: ""        // identifiant en cours de modification
    property string pending: ""        // combinaison tapée en attente (conflit)
    property string conflictWith: ""
    readonly property var items: { Shortcuts.revision; return Shortcuts.list() }
    property bool adding: false

    // Noms de touches en français : « Méta+Maj+S ».
    function pretty(k) {
        if (!k || k === "none") return qsTr("Désactivé")
        return k.split("\t").map(s => s.split("+").map(p => ({ Meta: qsTr("Méta"), Shift: qsTr("Maj"), Esc: qsTr("Échap"), Print: qsTr("Impr. écran"),
                                                                 Space: qsTr("Espace"), Return: qsTr("Entrée"), Del: qsTr("Suppr") })[p] || p).join(" + ")).join(" " + qsTr("ou") + " ")
    }
    function startEdit(id) { editing = id; pending = ""; conflictWith = ""; catcher.forceActiveFocus() }
    function commit(keys) {
        if (page.editing === "__new") { newKeys = keys; editing = ""; return }
        Shortcuts.set(editing, keys); editing = ""; pending = ""; conflictWith = ""
    }
    property string newKeys: ""

    // Capture des touches pendant la modification.
    Item {
        id: catcher
        width: 0; height: 0
        focus: page.editing !== ""
        Keys.onPressed: (ev) => {
            ev.accepted = true
            if (ev.key === Qt.Key_Escape && ev.modifiers === Qt.NoModifier) { page.editing = ""; page.pending = ""; return }
            if (ev.key === Qt.Key_Backspace && ev.modifiers === Qt.NoModifier) { page.commit(""); return }
            const k = Shortcuts.fromKey(ev.key, ev.modifiers)
            if (k === "") return
            const c = Shortcuts.conflict(page.editing, k)
            if (c) { page.pending = k; page.conflictWith = c; return }
            page.commit(k)
        }
    }

    // Sens du défilement (ADR 0068) : appliqué tout de suite, puis par le shell à chaque branchement.
    function setScroll(key, on) {
        Preferences.setValue(key, on)
        Pointer.apply(String(Preferences.value("input/naturalScroll", true)) !== "false",
                      String(Preferences.value("input/naturalScrollMouse", false)) === "true")
    }
    Label { text: qsTr("Défilement"); level: Label.Secondary; font.pixelSize: Theme.fsXs; height: 24; verticalAlignment: Text.AlignBottom }
    Item { width: 1; height: Theme.space1 }
    SettingsRow {
        title: qsTr("Défilement naturel du pavé tactile")
        description: qsTr("Le contenu suit les doigts, comme sur un téléphone : glisser vers le haut fait descendre la page.")
        Switch { checked: String(Preferences.value("input/naturalScroll", true)) !== "false"; onToggled: (c) => page.setScroll("input/naturalScroll", c) }
    }
    SettingsRow {
        title: qsTr("Défilement naturel de la souris")
        description: qsTr("Inverse aussi le sens de la molette.")
        Switch { checked: String(Preferences.value("input/naturalScrollMouse", false)) === "true"; onToggled: (c) => page.setScroll("input/naturalScrollMouse", c) }
    }
    Label { text: qsTr("Raccourcis"); level: Label.Secondary; font.pixelSize: Theme.fsXs; height: 28; verticalAlignment: Text.AlignBottom }
    Item {
        width: parent.width; height: 44
        Label { text: qsTr("Cliquez sur un raccourci puis appuyez sur la nouvelle combinaison."); level: Label.Secondary; anchors.verticalCenter: parent.verticalCenter; width: parent.width - resetAll.width - Theme.space3; elide: Text.ElideRight }
        Button { id: resetAll; text: qsTr("Tout rétablir"); variant: Button.Secondary; anchors { right: parent.right; verticalCenter: parent.verticalCenter } onClicked: Shortcuts.resetAll() }
    }

    Repeater {
        model: page.items
        delegate: Column {
            id: row
            required property var modelData
            required property int index
            width: page.width
            Label {
                visible: row.index === 0 || page.items[row.index - 1].section !== row.modelData.section
                text: row.modelData.section
                level: Label.Secondary; font.pixelSize: Theme.fsXs; height: 32; verticalAlignment: Text.AlignBottom; bottomPadding: 4
            }
            SettingsRow {
                width: parent.width
                title: row.modelData.label
                description: page.editing === row.modelData.id && page.pending !== ""
                             ? qsTr("« %1 » est déjà utilisé par %2.").arg(page.pretty(page.pending)).arg(page.conflictWith)
                             : page.editing === row.modelData.id ? qsTr("Appuyez sur la combinaison… (Échap : annuler, Retour arrière : désactiver)")
                             : row.modelData.custom ? row.modelData.command
                             : row.modelData.keys !== row.modelData.defaultKeys ? qsTr("Par défaut : %1").arg(page.pretty(row.modelData.defaultKeys)) : ""
                Row {
                    spacing: Theme.space2
                    Button {
                        visible: page.editing === row.modelData.id && page.pending !== ""
                        text: qsTr("Remplacer"); variant: Button.Primary
                        onClicked: page.commit(page.pending)
                    }
                    Button {
                        visible: !row.modelData.custom && row.modelData.keys !== row.modelData.defaultKeys && page.editing !== row.modelData.id
                        text: qsTr("Rétablir"); variant: Button.Ghost
                        onClicked: Shortcuts.reset(row.modelData.id)
                    }
                    Button {
                        visible: row.modelData.custom && page.editing !== row.modelData.id
                        text: qsTr("Retirer"); variant: Button.Ghost
                        onClicked: Shortcuts.removeCustom(row.modelData.id)
                    }
                    Rectangle {
                        width: keyLabel.implicitWidth + Theme.space3 * 2; height: 30; radius: Theme.radiusMd
                        color: page.editing === row.modelData.id ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : keyMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceSunken
                        border.width: page.editing === row.modelData.id ? 1.5 : 1
                        border.color: page.editing === row.modelData.id ? Theme.accent : Theme.border
                        Label {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: page.editing === row.modelData.id ? (page.pending ? page.pretty(page.pending) : qsTr("…")) : page.pretty(row.modelData.keys)
                            font.pixelSize: Theme.fsSm
                        }
                        MouseArea { id: keyMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.startEdit(row.modelData.id) }
                    }
                }
            }
        }
    }

    // ---------- Ajouter un raccourci personnel ----------
    Item { width: 1; height: Theme.space4 }
    Button { visible: !page.adding; text: qsTr("Ajouter un raccourci…"); variant: Button.Secondary; onClicked: { page.adding = true; page.newKeys = ""; nameIn.input.forceActiveFocus() } }
    Column {
        visible: page.adding
        width: parent.width
        spacing: Theme.space2
        Label { text: qsTr("Nouveau raccourci"); level: Label.Secondary; font.pixelSize: Theme.fsXs }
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
        Field { id: nameIn; placeholder: qsTr("Nom (ex. Ouvrir Thunderbird)") }
        Field { id: cmdIn; placeholder: qsTr("Commande (ex. thunderbird)") }
        Row {
            spacing: Theme.space2
            Rectangle {
                width: Math.max(140, newLabel.implicitWidth + Theme.space3 * 2); height: 34; radius: Theme.radiusMd
                color: page.editing === "__new" ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : Theme.surfaceSunken
                border.width: page.editing === "__new" ? 1.5 : 1
                border.color: page.editing === "__new" ? Theme.accent : Theme.border
                Label { id: newLabel; anchors.centerIn: parent; font.pixelSize: Theme.fsSm
                        text: page.editing === "__new" ? (page.pending ? page.pretty(page.pending) : qsTr("Appuyez…")) : page.newKeys ? page.pretty(page.newKeys) : qsTr("Choisir les touches") }
                MouseArea { anchors.fill: parent; onClicked: page.startEdit("__new") }
            }
            Button {
                visible: page.editing === "__new" && page.pending !== ""
                text: qsTr("Utiliser quand même"); variant: Button.Ghost
                onClicked: page.commit(page.pending)
            }
            Button {
                text: qsTr("Ajouter"); variant: Button.Primary
                enabled: nameIn.input.text.trim() !== "" && cmdIn.input.text.trim() !== "" && page.newKeys !== ""
                onClicked: { if (Shortcuts.addCustom(nameIn.input.text, cmdIn.input.text, page.newKeys)) { page.adding = false; nameIn.input.text = ""; cmdIn.input.text = "" } }
            }
            Button { text: qsTr("Annuler"); variant: Button.Ghost; onClicked: { page.adding = false; page.editing = "" } }
        }
        Label {
            visible: page.editing === "__new" && page.pending !== ""
            text: qsTr("« %1 » est déjà utilisé par %2.").arg(page.pretty(page.pending)).arg(page.conflictWith)
            color: Theme.warning; font.pixelSize: Theme.fsSm
        }
    }

    // ---------- Raccourcis fixes ----------
    Label { text: qsTr("Autres raccourcis"); level: Label.Secondary; font.pixelSize: Theme.fsXs; height: 40; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
    Repeater {
        model: [
            [qsTr("Méta") + " " + qsTr("ou") + " " + qsTr("Méta") + " + " + qsTr("Espace"), qsTr("Recherche")],
            [qsTr("Méta") + " + Tab", qsTr("Changer de fenêtre")],
            [qsTr("Méta") + " + ← / →", qsTr("Placer la fenêtre à gauche / à droite")],
            [qsTr("Méta") + " + ↑", qsTr("Agrandir la fenêtre")],
            [qsTr("Méta") + " + 1 … 9", qsTr("Aller à l'espace de travail")],
            ["Ctrl + " + qsTr("Méta") + " + ← / →", qsTr("Bureau virtuel précédent / suivant")],
            [qsTr("Échap"), qsTr("Fermer le panneau ou le menu ouvert")]
        ]
        delegate: SettingsRow {
            required property var modelData
            width: page.width
            title: modelData[1]
            Label { text: modelData[0]; level: Label.Secondary }
        }
    }
}
