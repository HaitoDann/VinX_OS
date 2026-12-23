import QtQuick
import QtTest
import Vinx.Theme
import Vinx.Controls
import "../../apps/studio"
import "../../qml/Vinx/Shell/StudioDocument.js" as Doc
import "../../qml/Vinx/Shell/StudioComponents.js" as Kit

// VinX Studio (ADR 0084) : glisser-déposer, sélection, inspecteur et historique, sur l'aperçu réel.
Item {
    id: root
    width: 1000; height: 640

    Project { id: project }
    ComponentList {
        id: list
        width: 200; height: 600
        onDragMoved: (c, x, y) => stage.dragOver(c.type, x, y)
        onDropped: (c) => stage.dropNew(c.type)
        onChosen: (c) => project.add(c.type)
    }
    Stage { id: stage; x: 200; width: 520; height: 600; project: project }
    Inspector { id: inspector; x: 720; width: 276; height: 600; project: project; icons: ["wifi", "moon"] }

    TestCase {
        name: "StudioStage"
        when: windowShown

        function init() { project.load(Kit.template("page"), true); stage.editing = true; wait(120) }
        function types() { return Doc.children(project.doc.root).map(n => n.type).join() }
        function find(item, check) {
            if (check(item)) return item
            for (let i = 0; i < item.children.length; ++i) { const r = find(item.children[i], check); if (r) return r }
            return null
        }
        function center(path) { const r = stage.rectOf(path); return Qt.point(stage.x + r.x + r.width / 2, r.y + r.height / 2) }
        function drag(item, x, y, to) {
            mousePress(item, x, y)
            const p = root.mapToItem(item, to.x, to.y)
            for (let i = 1; i <= 5; ++i) mouseMove(item, x + (p.x - x) * i / 5, y + (p.y - y) * i / 5)
            mouseRelease(item, p.x, p.y)
            wait(60)
        }

        // Chaque composant du catalogue se charge vraiment, avec toutes ses options.
        function test_every_component_loads() {
            for (const c of Kit.components) {
                project.load(Kit.template("page"), true)
                verify(project.add(c.type), c.type)
                compare(stage.buildError, "", c.type)
                compare(project.node.type, c.type)
                verify(stage.itemAt(project.path) !== null, c.type)
                for (const p of c.props.filter(p => p.type === "enum"))
                    for (const o of p.options) { project.setProp(p.name, o.v); compare(stage.buildError, "", c.type + " " + o.v) }
                for (const s of Kit.sources)
                    for (const p of c.props.filter(p => p.data)) { project.setProp(p.name, s.v); compare(stage.buildError, "", c.type + " " + s.v) }
                compare(project.code.length, 0, c.type)
            }
        }
        function test_drag_from_list() {
            const button = find(list, it => it.objectName === "palette:Button")
            const line = stage.rectOf([1])
            drag(button, 20, 10, Qt.point(stage.x + line.x + 40, line.y + 4))     // moitié haute de la ligne
            compare(types(), "Label,Button,ListRow")
            compare(project.path.join(), "1")
            verify(project.text.indexOf("Button {") > 0)
            compare(stage.drop, null)
        }
        function test_drag_into_empty_row() {
            project.add("ListRow"); wait(80)
            const box = stage.rectOf([2])
            const sw = find(list, it => it.objectName === "palette:Slider")
            drag(sw, 20, 10, Qt.point(stage.x + box.x + box.width / 2, box.y + box.height / 2))
            compare(Doc.nodeAt(project.doc, [2, 0]).type, "Slider")
        }
        function test_drop_outside_does_nothing() {
            const before = project.text
            drag(find(list, it => it.objectName === "palette:Button"), 20, 10, Qt.point(30, 560))
            compare(project.text, before)
        }
        function test_select_and_move_on_stage() {
            const overlay = find(stage, it => it.objectName === "studioOverlay")
            const p = center([1, 0])
            mouseClick(root, p.x, p.y)
            compare(project.path.join(), "1,0")
            // Un clic ne change pas le fichier.
            verify(!project.dirty)
            const from = stage.rectOf([1]), title = stage.rectOf([0])
            drag(overlay, from.x + 30, from.y + from.height - 8, Qt.point(stage.x + title.x + 20, title.y + 2))
            compare(types(), "ListRow,Label")
            project.undo()
            compare(types(), "Label,ListRow"); verify(!project.dirty)
            project.redo()
            compare(types(), "ListRow,Label")
        }
        function test_try_mode_works_for_real() {
            stage.editing = false; wait(60)
            const sw = stage.itemAt([1, 0]), p = center([1, 0])
            compare(sw.checked, false)
            mouseClick(root, p.x, p.y)
            compare(sw.checked, true)
            verify(!project.dirty)
        }
        function test_inspector_edits_text() {
            project.path = [1]; wait(20)
            const input = find(inspector, it => it.text === "Premier réglage" && it.cursorPosition !== undefined)
            verify(input)
            input.forceActiveFocus(); input.selectAll()
            for (const c of "Son \"a\"") keyClick(c)
            compare(Doc.textOf(Doc.get(project.node, "title")), "Son \"a\"")
            compare(input.text, "Son \"a\"")
            verify(input.activeFocus)                    // le champ n'est pas recréé pendant la frappe
            compare(project.undoStack.length, 1)         // une suite de frappes = une étape
        }
        // Texte illisible : l'aperçu reste, et aucun geste n'écrase ce qui est écrit.
        function test_broken_text_is_protected() {
            const broken = project.text.replace("ListRow {", "ListRow {{")
            project.change(broken, "code")
            verify(project.error !== null); verify(project.error.line > 0)
            verify(stage.content !== null)
            project.add("Button"); project.path = [0]; project.removeSelected(); project.setProp("text", "\"x\"")
            compare(project.text, broken)
            project.undo()
            compare(project.error, null)
        }
        function test_code_needs_consent() {
            project.receive("import QtQuick\nimport Vinx.Theme\nimport Vinx.Controls\nColumn {\n    Component.onCompleted: Theme.accentId = \"corail\"\n    Label { text: \"a\" }\n}\n")
            compare(Theme.accentId, "vert")
            compare(project.code.length, 1)
            project.codeAllowed = true
            compare(Theme.accentId, "corail")
            Theme.accentId = "vert"
            project.receive(project.text.replace("\"a\"", "\"b\""))
            compare(project.codeAllowed, false)
            compare(Theme.accentId, "vert")
        }
        function test_widget() {
            project.load(Kit.template("widget"), true); wait(80)
            compare(stage.buildError, ""); compare(project.kind, "widget")
            compare(stage.content.width, 260)
            const clock = stage.itemAt([0, 0])
            verify(/^\d\d:\d\d$/.test(clock.text), clock.text)
        }
        function test_duplicate_and_remove() {
            project.path = [1, 0]; project.duplicate()           // une ligne n'a qu'un contrôle
            compare(types(), "Label,ListRow,Switch")
            project.removeSelected()
            compare(types(), "Label,ListRow"); compare(project.path.length, 0)
        }
    }
}
