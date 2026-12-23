import QtQuick
import Vinx.Theme
import Vinx.Controls

// QML du document, modifiable. L'aperçu suit la frappe ; un texte illisible n'efface pas le dernier aperçu.
Rectangle {
    id: root
    required property var project
    color: Theme.surfaceSunken
    readonly property int errorLine: project.error ? project.error.line : 0

    function sync() {
        if (edit.text === project.text) return
        const pos = edit.cursorPosition
        edit.loading = true
        edit.text = project.text
        edit.cursorPosition = Math.min(pos, edit.length)
        edit.loading = false
    }
    // Reporte tout de suite une frappe en attente (avant d'enregistrer, d'annuler…).
    function flush() { if (typing.running) { typing.stop(); project.change(edit.text, "code") } }
    Connections { target: root.project; function onTextChanged() { if (!typing.running) root.sync() } }
    Component.onCompleted: sync()
    Timer { id: typing; interval: 350; onTriggered: root.project.change(edit.text, "code") }

    FontMetrics { id: fm; font: edit.font }
    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: Math.max(width, edit.x + edit.contentWidth + Theme.space4)
        contentHeight: Math.max(height, edit.contentHeight + Theme.space3 * 2)
        boundsBehavior: Flickable.StopAtBounds
        function show(r) {
            if (r.y + edit.y < contentY) contentY = Math.max(0, r.y)
            else if (r.y + r.height + edit.y > contentY + height) contentY = r.y + r.height + edit.y - height
            if (r.x + edit.x < contentX + 48) contentX = Math.max(0, r.x + edit.x - 48)
            else if (r.x + edit.x > contentX + width - 16) contentX = r.x + edit.x - width + 16
        }
        Rectangle {
            visible: root.errorLine > 0
            y: edit.y + (root.errorLine - 1) * (edit.contentHeight / Math.max(1, edit.lineCount))
            width: flick.contentWidth; height: edit.contentHeight / Math.max(1, edit.lineCount)
            color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.16)
        }
        Text {
            x: Theme.space2; y: edit.y; width: 28
            horizontalAlignment: Text.AlignRight
            font: edit.font; color: Theme.textTertiary
            text: { let s = ""; for (let i = 1; i <= edit.lineCount; ++i) s += i + "\n"; return s }
        }
        TextEdit {
            id: edit
            objectName: "studioCode"
            property bool loading: false
            x: 48; y: Theme.space3
            width: Math.max(contentWidth, flick.width - x)
            font.family: "IBM Plex Mono"; font.pixelSize: Theme.fsSm
            color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
            selectByMouse: true
            textFormat: TextEdit.PlainText
            Accessible.name: qsTr("Code QML")
            onTextChanged: if (!loading) typing.restart()
            onCursorRectangleChanged: if (activeFocus) flick.show(cursorRectangle)
            Keys.onTabPressed: insert(cursorPosition, "    ")
            // Entrée : garder le retrait de la ligne.
            Keys.onReturnPressed: {
                const before = text.slice(0, cursorPosition), line = before.slice(before.lastIndexOf("\n") + 1)
                insert(cursorPosition, "\n" + /^ */.exec(line)[0] + (/\{\s*$/.test(line) ? "    " : ""))
            }
        }
    }
}
