import QtQuick
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Document en cours : son texte QML (seule source de vérité), l'arbre lu, la sélection et l'historique.
QtObject {
    id: project
    property string text: ""
    property string savedText: ""
    property var doc: null                 // dernier arbre lisible
    property var error: null               // { message, line } si le texte actuel est illisible
    property var path: []                  // nœud sélectionné
    property bool codeAllowed: false       // l'utilisateur accepte d'exécuter le code du document
    readonly property bool dirty: text !== savedText
    readonly property var node: doc ? Doc.nodeAt(doc, path) : null
    readonly property string kind: doc && doc.root.type === "Widget" ? "widget" : "page"
    readonly property var code: doc ? Kit.codeIn(doc) : []

    property var undoStack: []
    property var redoStack: []
    property string lastTag: ""
    property double lastTime: 0

    function _apply(t) {
        text = t
        try {
            doc = Doc.parse(t)
            error = null
            let p = path.slice()
            while (p.length && !Doc.nodeAt(doc, p)) p.pop()
            path = p
        } catch (e) {
            if (e.line === undefined) throw e
            error = { message: e.message, line: e.line }
        }
    }
    // Nouveau document : l'historique repart de zéro.
    function load(t, saved) {
        undoStack = []; redoStack = []; lastTag = ""
        path = []; codeAllowed = false; doc = null
        savedText = saved ? t : ""
        _apply(t)
    }
    // Change le texte. Une même suite de frappes (même « tag ») ne fait qu'une étape à annuler.
    function change(t, tag) {
        if (t === text) return
        const now = Date.now()
        if (!tag || tag !== lastTag || now - lastTime > 1500) undoStack = undoStack.concat([text]).slice(-200)
        lastTag = tag || ""; lastTime = now
        redoStack = []
        _apply(t)
    }
    // Texte venu d'ailleurs (Claude, un autre éditeur) : son code n'est plus exécuté sans nouvel accord.
    function receive(t) { codeAllowed = false; change(t) }
    function undo() {
        if (!undoStack.length) return
        const t = undoStack[undoStack.length - 1]
        redoStack = redoStack.concat([text]); undoStack = undoStack.slice(0, -1); lastTag = ""
        _apply(t)
    }
    function redo() {
        if (!redoStack.length) return
        const t = redoStack[redoStack.length - 1]
        undoStack = undoStack.concat([text]); redoStack = redoStack.slice(0, -1); lastTag = ""
        _apply(t)
    }

    // Modification visuelle : fn(copie de l'arbre) renvoie le chemin à sélectionner, ou null pour renoncer.
    // Impossible tant que le texte est illisible : on écraserait ce que l'utilisateur est en train d'écrire.
    function edit(fn, tag) {
        if (error || !doc) return false
        const d = Doc.clone(doc), p = fn(d)
        if (!p) return false
        Kit.fixImports(d)
        change(Doc.write(d), tag)
        path = p
        return true
    }
    function setProp(name, value) {
        const p = path
        edit(d => { Doc.set(Doc.nodeAt(d, p), name, value); return p }, "prop:" + p.join(".") + ":" + name)
    }
    function setSetting(key) {
        const p = path
        edit(d => { Kit.bindSetting(Doc.nodeAt(d, p), key); return p })
    }
    function add(type, parent, index) {
        return edit(d => {
            const at = parent ? { parent: parent, index: index } : Kit.placeFor(d, path, type)
            if (!at) return null
            Doc.insert(Doc.nodeAt(d, at.parent), at.index, Kit.create(type))
            return at.parent.concat([at.index])
        })
    }
    function move(from, parent, index) { return edit(d => Doc.move(d, from, parent, index)) }
    function moveBy(step) {
        if (!path.length) return
        const parent = path.slice(0, -1), i = path[path.length - 1]
        const count = Doc.children(Doc.nodeAt(doc, parent)).length
        if (i + step >= 0 && i + step < count) move(path, parent, step > 0 ? i + 2 : i - 1)
    }
    function removeSelected() {
        if (!path.length) return
        const p = path
        edit(d => { Doc.remove(Doc.nodeAt(d, p.slice(0, -1)), p[p.length - 1]); return p.slice(0, -1) })
    }
    function duplicate() {
        if (!path.length) return
        const p = path
        edit(d => {
            const parent = p.slice(0, -1), copy = Doc.clone(Doc.nodeAt(d, p))
            // Deux « id » identiques rendraient le fichier invalide.
            const clean = n => { n.members = n.members.filter(m => !(m.k === "prop" && m.name === "id")); Doc.children(n).forEach(clean) }
            clean(copy)
            // Une ligne de réglage ne contient qu'un contrôle : la copie se place après elle.
            const at = Kit.accepts(Doc.nodeAt(d, parent), copy.type) ? { parent: parent, index: p[p.length - 1] + 1 } : Kit.placeFor(d, parent, copy.type)
            if (!at) return null
            Doc.insert(Doc.nodeAt(d, at.parent), at.index, copy)
            return at.parent.concat([at.index])
        })
    }
}
