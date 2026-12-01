import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import "Emoji.js" as Emoji

// Sélecteur d'emoji (Méta+., ADR 0060) : recherche en français, récents, catégories.
// Entrée ou clic : l'emoji part dans le presse-papiers puis est collé dans l'application active
// (wtype, s'il est installé) ; sinon une bulle propose de le coller avec Ctrl+V.
Column {
    id: panel
    width: 400
    spacing: Theme.space2
    signal done()

    readonly property int columns: 9
    readonly property real cell: width / columns
    property int selected: 0
    property string category: "recent"
    readonly property var labels: ({ smileys: qsTr("Smileys"), gestes: qsTr("Personnes"), coeurs: qsTr("Symboles"),
                                     nature: qsTr("Nature"), nourriture: qsTr("Nourriture"), activites: qsTr("Activités"), objets: qsTr("Objets") })
    function recent() { try { return JSON.parse(Preferences.value("emoji/recent", "[]")) } catch (e) { return [] } }
    // Accents ignorés : « coeur » trouve « cœur », « fete » trouve « fête ».
    function fold(s) { return s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/œ/g, "oe") }
    readonly property var shown: {
        const q = fold(field.text.trim())
        if (q !== "") {
            const words = q.split(/\s+/)
            const out = []
            for (const c of Emoji.categories)
                for (const it of c.items) { const k = fold(it[1]); if (words.every(w => k.includes(w))) out.push(it) }
            return out
        }
        if (category === "recent") {
            const r = recent()
            if (r.length) return r.map(e => [e, ""])
            return Emoji.categories[0].items
        }
        const c = Emoji.categories.find(c => c.id === category)
        return c ? c.items : []
    }
    function reset() { field.text = ""; selected = 0; category = recent().length ? "recent" : "smileys"; field.forceActiveFocus() }
    function pick(i) {
        const it = shown[i]
        if (!it) return
        const r = [it[0]].concat(recent().filter(e => e !== it[0])).slice(0, 18)
        Preferences.setValue("emoji/recent", JSON.stringify(r))
        Clipboard.copyText(it[0])
        done()
        // Collage dans la fenêtre active, une fois le panneau fermé et le focus rendu.
        pasteTimer.restart()
    }
    Timer {
        id: pasteTimer
        interval: 250
        onTriggered: if (!Session.run("wtype", ["-M", "ctrl", "v", "-m", "ctrl"]))
            Notifications.notify(qsTr("Emoji"), qsTr("Emoji copié"), qsTr("Collez-le avec Ctrl+V."))
    }

    Rectangle {
        width: parent.width; height: 38
        radius: Theme.radiusMd
        color: Theme.surfaceHover
        Icon { id: lens; name: "search"; width: 15; height: 15; color: Theme.textSecondary; anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter } }
        TextInput {
            id: field
            objectName: "emojiSearch"
            anchors { left: lens.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily; font.pixelSize: Theme.fsMd
            color: Theme.text; selectionColor: Theme.accent; clip: true
            onTextChanged: panel.selected = 0
            Keys.onRightPressed: panel.selected = Math.min(panel.shown.length - 1, panel.selected + 1)
            Keys.onLeftPressed: panel.selected = Math.max(0, panel.selected - 1)
            Keys.onDownPressed: panel.selected = Math.min(panel.shown.length - 1, panel.selected + panel.columns)
            Keys.onUpPressed: panel.selected = Math.max(0, panel.selected - panel.columns)
            Keys.onReturnPressed: panel.pick(panel.selected)
            Keys.onEnterPressed: panel.pick(panel.selected)
            Keys.onEscapePressed: panel.done()
        }
        Label { visible: field.text === ""; text: qsTr("Rechercher un emoji (cœur, pouce, fête…)"); level: Label.Tertiary; anchors { left: field.left; verticalCenter: parent.verticalCenter } }
    }

    // Catégories.
    Row {
        visible: field.text === ""
        spacing: 2
        Repeater {
            model: [{ id: "recent", icon: "🕘" }].concat(Emoji.categories.map(c => ({ id: c.id, icon: c.icon })))
            Rectangle {
                required property var modelData
                width: (panel.width - 2 * 7) / 8; height: 30; radius: Theme.radiusMd
                color: panel.category === modelData.id ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : catMouse.containsMouse ? Theme.surfaceHover : "transparent"
                Text { anchors.centerIn: parent; text: modelData.icon; font.pixelSize: 17 }
                MouseArea { id: catMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { panel.category = modelData.id; panel.selected = 0; field.forceActiveFocus() } }
            }
        }
    }
    Label {
        text: field.text !== "" ? (panel.shown.length ? qsTr("Résultats") : qsTr("Aucun emoji trouvé"))
              : panel.category === "recent" ? qsTr("Récents") : panel.labels[panel.category] || ""
        level: Label.Tertiary; font.pixelSize: Theme.fsXs; font.capitalization: Font.AllUppercase; font.letterSpacing: 0.6
    }
    GridView {
        id: gridView
        width: parent.width
        height: Math.min(Math.ceil(panel.shown.length / panel.columns), 6) * panel.cell
        cellWidth: panel.cell; cellHeight: panel.cell
        clip: true
        model: panel.shown
        currentIndex: panel.selected
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
        delegate: Rectangle {
            required property var modelData
            required property int index
            width: panel.cell; height: panel.cell; radius: Theme.radiusMd
            color: index === panel.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : emojiMouse.containsMouse ? Theme.surfaceHover : "transparent"
            Text { anchors.centerIn: parent; text: modelData[0]; font.pixelSize: 24 }
            MouseArea { id: emojiMouse; anchors.fill: parent; hoverEnabled: true; onEntered: panel.selected = index; onClicked: panel.pick(index) }
        }
    }
    Item {
        width: parent.width; height: 24
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 60; elide: Text.ElideRight
            text: { const it = panel.shown[panel.selected]; return it ? it[0] + "  " + (it[1] ? it[1].split(" ").slice(0, 3).join(" ") : "") : "" }
            level: Label.Secondary; font.pixelSize: Theme.fsSm
        }
        Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: qsTr("Entrée"); level: Label.Tertiary; font.pixelSize: Theme.fsXs }
    }
}
