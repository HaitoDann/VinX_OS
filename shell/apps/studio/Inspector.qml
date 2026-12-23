import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Propriétés du composant sélectionné. Seules les propriétés du catalogue sont proposées ; une valeur
// écrite en code est montrée telle quelle.
Flickable {
    id: root
    required property var project
    property var icons: []
    readonly property var node: project.node
    readonly property string type: node ? node.type : ""     // le formulaire n'est refait que si le type change
    readonly property var def: Kit.find(type)
    readonly property bool isRoot: project.path.length === 0
    contentHeight: column.height + Theme.space4 * 2
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    function raw(name) { return node ? Doc.get(node, name) : undefined }

    Column {
        id: column
        x: Theme.space4; y: Theme.space4
        width: root.width - Theme.space4 * 2
        spacing: Theme.space4
        enabled: !root.project.error
        opacity: enabled ? 1 : 0.5

        Column {
            width: parent.width
            spacing: 2
            Label { text: root.def ? root.def.name : root.type; font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; width: parent.width }
            Label { text: root.isRoot ? qsTr("Racine du document") : root.type; level: Label.Secondary; font.pixelSize: Theme.fsSm }
        }
        Row {
            visible: !root.isRoot
            spacing: Theme.space1
            IconButton { iconName: "arrow-up"; toolTip: qsTr("Monter"); onClicked: root.project.moveBy(-1) }
            IconButton { iconName: "arrow-up"; rotation: 180; toolTip: qsTr("Descendre"); onClicked: root.project.moveBy(1) }
            IconButton { iconName: "doc"; toolTip: qsTr("Dupliquer"); onClicked: root.project.duplicate() }
            IconButton { iconName: "trash"; toolTip: qsTr("Supprimer"); onClicked: root.project.removeSelected() }
        }
        Label {
            visible: !root.def
            width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary
            text: qsTr("Ce composant n'est pas dans le catalogue. Il est gardé tel quel ; modifiez-le dans la vue QML.")
        }

        Repeater {
            model: root.def ? root.def.props : []
            Column {
                id: editor
                required property var modelData
                readonly property string name: modelData.name
                readonly property var value: root.raw(name)
                readonly property string shown: value === undefined ? modelData.def : value
                readonly property bool isSetting: !!root.node && !!root.def && !!root.def.setting && root.def.setting.prop === name && Kit.settingOf(root.node) !== null
                readonly property var source: Kit.sources.find(s => s.v === shown) || null
                // Valeur que ce formulaire sait modifier.
                readonly property bool simple: {
                    if (isSetting || source) return false
                    if (modelData.type === "text" || modelData.type === "icon") return Doc.textOf(shown) !== undefined
                    if (modelData.type === "bool") return shown === "true" || shown === "false"
                    if (modelData.type === "number") return /^-?\d+(\.\d+)?$/.test(shown)
                    if (modelData.type === "list") return Doc.listOf(shown) !== undefined
                    return shown === "" || modelData.options.some(o => o.v === shown)
                }
                function put(kind, v) { root.project.setProp(name, Kit.encode(kind, v, modelData.plain)) }
                width: column.width
                spacing: 6

                Label { text: editor.modelData.label; font.pixelSize: Theme.fsSm; font.weight: Font.Medium; level: Label.Secondary; width: parent.width }
                Field {
                    visible: editor.simple && editor.modelData.type === "text"
                    label: editor.modelData.label
                    value: visible ? Doc.textOf(editor.shown) : ""
                    onEdited: (t) => editor.put("text", t)
                }
                Field {
                    visible: editor.simple && editor.modelData.type === "number"
                    label: editor.modelData.label; number: true
                    value: visible ? editor.shown : ""
                    onCommitted: (t) => {
                        const v = Number(t.replace(",", "."))
                        if (t.trim() === "" || !isFinite(v)) { input.text = value; return }
                        const m = editor.modelData
                        const c = Math.min(m.max === undefined ? 1e6 : m.max, Math.max(m.min === undefined ? -1e6 : m.min, Math.round(v * 1000) / 1000))
                        input.text = String(c)
                        if (String(c) !== editor.shown) root.project.setProp(editor.name, String(c))
                    }
                }
                Field {
                    visible: editor.simple && editor.modelData.type === "list"
                    label: editor.modelData.label; multiline: true
                    value: visible ? Doc.listOf(editor.shown).join("\n") : ""
                    onEdited: (t) => editor.put("list", t.split("\n"))
                }
                Switch {
                    visible: editor.simple && editor.modelData.type === "bool"
                    readonly property bool wanted: editor.shown === "true"
                    onWantedChanged: checked = wanted
                    Component.onCompleted: checked = wanted
                    onToggled: (on) => editor.put("raw", on)
                    Accessible.name: editor.modelData.label
                }
                Chips {
                    visible: editor.modelData.type === "enum"
                    options: editor.modelData.options || []
                    value: editor.shown
                    onChosen: (v) => root.project.setProp(editor.name, v)
                }
                // Icônes : « aucune » puis le jeu VinX.
                Flow {
                    visible: editor.modelData.type === "icon"
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: editor.modelData.type === "icon" ? [""].concat(root.icons) : []
                        Rectangle {
                            id: cell
                            required property string modelData
                            readonly property bool on: Doc.textOf(editor.shown) === modelData
                            width: 28; height: 28; radius: Theme.radiusXs
                            color: on ? Theme.accent : cellMouse.containsMouse ? Theme.surfaceActive : "transparent"
                            Accessible.role: Accessible.RadioButton; Accessible.name: modelData || qsTr("Aucune icône"); Accessible.checked: on
                            Icon { anchors.centerIn: parent; width: 16; height: 16; visible: cell.modelData !== ""; name: cell.modelData; color: cell.on ? Theme.accentText : Theme.text }
                            Label { anchors.centerIn: parent; visible: cell.modelData === ""; text: "—"; color: cell.on ? Theme.accentText : Theme.textSecondary }
                            MouseArea { id: cellMouse; anchors.fill: parent; hoverEnabled: true; onClicked: editor.put("icon", cell.modelData) }
                        }
                    }
                }
                // Donnée du système à la place d'un texte fixe.
                Chips {
                    visible: editor.modelData.data === true
                    options: [{ v: "", t: qsTr("Texte fixe") }].concat(Kit.sources.map(s => ({ v: s.v, t: s.name })))
                    value: editor.source ? editor.source.v : editor.simple ? "" : "?"
                    onChosen: (v) => { if (v !== value) v === "" ? editor.put("text", qsTr("Texte")) : root.project.setProp(editor.name, v) }
                }
                Label {
                    visible: editor.isSetting
                    width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
                    text: qsTr("Suit la préférence ci-dessous. L'aperçu montre sa valeur par défaut.")
                }
                Column {
                    visible: !editor.simple && !editor.isSetting && !editor.source
                    width: parent.width
                    spacing: Theme.space1
                    Label { width: parent.width; text: editor.shown; font.family: "IBM Plex Mono"; font.pixelSize: Theme.fsSm; wrapMode: Text.WrapAnywhere; maximumLineCount: 4 }
                    Button { text: qsTr("Remplacer par une valeur simple"); variant: Button.Ghost; onClicked: root.project.setProp(editor.name, undefined) }
                }
            }
        }

        Column {
            id: setting
            visible: !!root.def && !!root.def.setting
            width: parent.width
            spacing: 6
            readonly property var current: visible && root.node ? Kit.settingOf(root.node) : null
            property bool bad: false
            onCurrentChanged: bad = false
            Label { text: qsTr("Préférence VinX"); font.pixelSize: Theme.fsSm; font.weight: Font.Medium; level: Label.Secondary }
            Field {
                label: qsTr("Préférence VinX")
                placeholder: qsTr("groupe/nom")
                value: setting.current ? setting.current.key : ""
                onCommitted: (t) => {
                    const key = t.trim()
                    if (key === value) { setting.bad = false; return }
                    setting.bad = key !== "" && !Kit.isKey(key)
                    if (!setting.bad) root.project.setSetting(key)
                }
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.fsSm
                color: setting.bad ? Theme.danger : Theme.textSecondary
                text: setting.bad ? qsTr("Écrivez une clé comme « dock/taille », sans espace ni accent.")
                                  : qsTr("Le contrôle lit et enregistre cette clé de shell.ini. Vide : il ne règle rien.")
            }
        }
    }
}
