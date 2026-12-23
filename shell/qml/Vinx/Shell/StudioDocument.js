.pragma library
// VinX Studio (ADR 0084) : lit et réécrit un fichier QML. Le texte est la seule source de vérité :
// ce que le Studio ne sait pas dessiner (fonctions, propriétés déclarées, commentaires, composants
// inconnus) est gardé tel quel, à sa place.
//
// Document : { head: "commentaires et pragma", imports: ["QtQuick", …], root: nœud }
// Nœud     : { type, members: [ … ] }
// Membre   : { k: "prop", name, value } | { k: "node", node } | { k: "raw", text } | { k: "comment", text }
//            blank: true si une ligne vide le précède.
// Un nœud est désigné par son chemin : [] pour la racine, [0, 2] pour le 3e enfant du 1er enfant.

function ParseError(message, line) { this.message = message; this.line = line }

function Reader(text) { this.s = text; this.i = 0 }
Reader.prototype = {
    line: function (at) { return this.s.slice(0, at === undefined ? this.i : at).split("\n").length },
    fail: function (message, at) { throw new ParseError(message, this.line(at)) },
    // Passe les blancs ; renvoie le nombre de sauts de ligne.
    space: function () {
        let n = 0
        while (this.i < this.s.length && /\s/.test(this.s[this.i])) { if (this.s[this.i] === "\n") ++n; ++this.i }
        return n
    },
    match: function (re) {   // re doit être « sticky »
        re.lastIndex = this.i
        const m = re.exec(this.s)
        if (m) this.i += m[0].length
        return m ? m[0] : null
    },
    comment: function () { return this.match(/\/\/[^\n]*|\/\*[\s\S]*?\*\//y) },
    // Passe une chaîne ou un gabarit `…` dont le guillemet ouvrant est au curseur.
    string: function () {
        const start = this.i, q = this.s[this.i++]
        while (this.i < this.s.length) {
            const c = this.s[this.i]
            if (c === "\\") { this.i += 2; continue }
            if (c === q) { ++this.i; return }
            if (c === "\n" && q !== "`") break
            if (q === "`" && c === "$" && this.s[this.i + 1] === "{") { ++this.i; this.block(); continue }
            ++this.i
        }
        this.fail("chaîne de texte non fermée", start)
    },
    // Avance d'un élément de code : chaîne, commentaire, expression régulière, bloc ou caractère.
    step: function (start) {
        const c = this.s[this.i]
        if (c === "\"" || c === "'" || c === "`") { this.string(); return }
        if (c === "{" || c === "(" || c === "[") { this.block(); return }
        if (c === "/") {
            if (this.comment()) return
            // « / » ouvre une expression régulière s'il suit un opérateur, sinon c'est une division.
            const before = this.s.slice(start, this.i).replace(/\s+$/, "")
            if ((before === "" || /[=(,:;!&|?{}\[+\-*%<>~^]$|\breturn$/.test(before))
                    && this.match(/\/(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^\/\\\n\[])+\/[a-z]*/y)) return
        }
        ++this.i
    },
    block: function () {
        const start = this.i, close = { "{": "}", "(": ")", "[": "]" }[this.s[this.i++]]
        while (this.i < this.s.length) {
            const c = this.s[this.i]
            if (c === close) { ++this.i; return }
            if (c === "}" || c === ")" || c === "]") this.fail("« " + close + " » attendu, « " + c + " » trouvé")
            this.step(start + 1)
        }
        this.fail("« " + this.s[start] + " » jamais fermé", start)
    },
    // Valeur d'une propriété : jusqu'à la fin de l'expression (règle du saut de ligne de JavaScript).
    value: function () {
        this.space()
        const start = this.i
        let end = start            // fin sans les blancs ni un commentaire de fin de ligne
        while (this.i < this.s.length) {
            const c = this.s[this.i]
            if (c === ";" || c === "}") break
            if (c === ")" || c === "]") this.fail("« " + c + " » en trop")
            if (c === "\n") {
                const before = this.s.slice(start, end)
                const next = this.s.slice(this.i).replace(/^(?:\s+|\/\/[^\n]*|\/\*[\s\S]*?\*\/)+/, "")
                if (end > start && !/[,+\-*\/%=&|<>?:!~^.]$/.test(before) && !/^(?:[?:.,&|+\-*\/%=<>]|\{(?!\s*\}))/.test(next)) break
                ++this.i
                continue
            }
            if (/\s/.test(c)) { ++this.i; continue }
            if (c === "/" && /^\/[\/*]/.test(this.s.slice(this.i, this.i + 2))) {
                const at = this.i
                this.comment()
                // Commentaire en fin de valeur : il devient un membre à part.
                if (/^[^\S\n]*(?:\n|$)/.test(this.s.slice(this.i)) && end > start) {
                    const rest = this.s.slice(this.i).replace(/^\s+/, "")
                    if (!/[,+\-*\/%=&|<>?:]$/.test(this.s.slice(start, end)) && !/^[?:.,&|+\-*\/%=<>]/.test(rest)) { this.i = at; break }
                }
                continue
            }
            this.step(start)
            end = this.i
        }
        if (end === start) this.fail("valeur manquante", start)
        if (this.s[this.i] !== ";") this.i = end
        else ++this.i
        return this.s.slice(start, end)
    },
    node: function (type) {     // curseur sur « { »
        const open = this.i++
        const node = { type: type, members: [] }
        for (;;) {
            const blank = this.space() > 1
            if (this.i >= this.s.length) this.fail("« { » de « " + type + " » jamais fermé", open)
            if (this.s[this.i] === "}") { ++this.i; return node }
            if (this.s[this.i] === ";") { ++this.i; continue }
            const m = this.member()
            if (blank && node.members.length) m.blank = true
            node.members.push(m)
        }
    },
    member: function () {
        const start = this.i
        const c = this.comment()
        if (c) return { k: "comment", text: c }
        const word = this.match(/[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*/y)
        if (!word) this.fail("« " + this.s[this.i] + " » inattendu")
        const after = this.i
        this.space()
        const next = this.s[this.i]
        if (next === ":") { ++this.i; return { k: "prop", name: word, value: this.value() } }
        if (next === "{") {
            if (/^[A-Z]/.test(word.split(".").pop())) return { k: "node", node: this.node(word) }
            this.block()                                        // font { … }, anchors { … }
            return { k: "raw", text: this.s.slice(start, this.i) }
        }
        if (/^(function|enum|component)$/.test(word)) {
            while (this.i < this.s.length && this.s[this.i] !== "{") this.step(start)
            if (this.i >= this.s.length) this.fail("« { » attendu après « " + word + " »", start)
            this.block()
        } else if (word === "signal") {
            this.match(/\w+[^\S\n]*(?:\([^)]*\))?/y)
        } else if (/^(property|readonly|required|default)$/.test(word)) {
            this.match(/[^\n:;}]*/y)
            if (this.s[this.i] === ":") { ++this.i; this.value() }
        } else if (this.match(/on\s+[\w.]+\s*(?=\{)/y)) {        // Behavior on x { … }
            this.block()
        } else this.fail("« : » ou « { » attendu après « " + word + " »", after)
        return { k: "raw", text: this.s.slice(start, this.i).replace(/\s+$/, "") }
    }
}

function parse(text) {
    const r = new Reader(String(text).replace(/\r\n?/g, "\n"))
    const doc = { head: "", imports: [], root: null }
    const head = []
    for (;;) {
        r.space()
        if (r.i >= r.s.length) r.fail("aucun composant dans ce fichier")
        const c = r.comment() || r.match(/pragma[^\n]*/y)
        if (c) { head.push(c); continue }
        const imp = r.match(/import\s[^\n;]*/y)
        if (!imp) break
        doc.imports.push(imp.replace(/^import\s+/, "").replace(/\s*\/\/.*$/, "").trim())
        if (r.s[r.i] === ";") ++r.i
    }
    doc.head = head.join("\n")
    const type = r.match(/[A-Za-z_][\w.]*/y)
    r.space()
    if (!type || !/^[A-Z]/.test(type.split(".").pop()) || r.s[r.i] !== "{") r.fail("composant attendu, par exemple « Column { »")
    doc.root = r.node(type)
    r.space()
    while (r.comment()) r.space()
    if (r.i < r.s.length) r.fail("texte après la fin du composant")
    return doc
}

// ---------- Écriture ----------
function writeNode(node, indent) {
    const pad = indent + "    "
    if (!node.members.length) return node.type + " {}"
    // Composant court et sans enfant : sur une ligne, comme le code de VinX.
    if (node.members.every(m => m.k === "prop" && m.value.indexOf("\n") < 0 && m.value.indexOf("//") < 0 && !m.blank)) {
        const one = node.type + " { " + node.members.map(m => m.name + ": " + m.value).join("; ") + " }"
        if (indent.length + one.length <= 100) return one
    }
    let out = node.type + " {\n"
    node.members.forEach((m, i) => {
        if (m.blank && i > 0) out += "\n"
        out += pad + (m.k === "prop" ? m.name + ": " + m.value : m.k === "node" ? writeNode(m.node, pad) : m.text) + "\n"
    })
    return out + indent + "}"
}
function write(doc) {
    return (doc.head ? doc.head + "\n" : "") + doc.imports.map(i => "import " + i + "\n").join("") + "\n" + writeNode(doc.root, "") + "\n"
}

// ---------- Arbre ----------
function children(node) { return node.members.filter(m => m.k === "node").map(m => m.node) }
function nodeAt(doc, path) {
    let n = doc ? doc.root : null
    for (let i = 0; n && i < path.length; ++i) n = children(n)[path[i]] || null
    return n
}
function get(node, name) {
    const m = node.members.find(x => x.k === "prop" && x.name === name)
    return m ? m.value : undefined
}
// Écrit une propriété ; undefined la retire. Une nouvelle propriété se place avant le premier enfant.
function set(node, name, value) {
    const i = node.members.findIndex(x => x.k === "prop" && x.name === name)
    if (value === undefined) { if (i >= 0) node.members.splice(i, 1); return }
    if (i >= 0) { node.members[i].value = value; return }
    let at = node.members.findIndex(x => x.k === "node")
    let last = -1
    node.members.forEach((x, k) => { if (x.k === "prop") last = k })
    at = last >= 0 ? last + 1 : (at >= 0 ? at : node.members.length)
    node.members.splice(at, 0, { k: "prop", name: name, value: value })
}
function insert(parent, index, node) {
    const places = []
    parent.members.forEach((m, i) => { if (m.k === "node") places.push(i) })
    const at = index < places.length ? places[Math.max(0, index)] : parent.members.length
    parent.members.splice(at, 0, { k: "node", node: node })
}
function remove(parent, index) {
    let n = -1
    const at = parent.members.findIndex(m => m.k === "node" && ++n === index)
    return at >= 0 ? parent.members.splice(at, 1)[0].node : null
}
function clone(x) { return JSON.parse(JSON.stringify(x)) }
function isInside(path, ancestor) { return ancestor.every((v, i) => path[i] === v) }

// Déplace un nœud ; renvoie son nouveau chemin, ou null si c'est impossible (racine, dans lui-même).
function move(doc, from, toParent, index) {
    if (!from.length || isInside(toParent, from)) return null
    const target = nodeAt(doc, toParent)
    const fromParent = from.slice(0, -1), fromIndex = from[from.length - 1]
    const node = remove(nodeAt(doc, fromParent), fromIndex)
    if (!node || !target) return null
    const sameParent = fromParent.join() === toParent.join()
    if (sameParent && fromIndex < index) --index
    index = Math.max(0, Math.min(index, children(target).length))
    insert(target, index, node)
    // Le retrait a pu décaler un ancêtre de la destination.
    const parent = toParent.slice(), d = fromParent.length
    if (!sameParent && parent.length > d && isInside(parent, fromParent) && parent[d] > fromIndex) --parent[d]
    return parent.concat([index])
}

// ---------- Valeurs ----------
function quote(text) {
    return "\"" + String(text).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, "\\n").replace(/\t/g, "\\t") + "\""
}
const STRING = /^(?:"(?:[^"\\\n]|\\[\s\S])*"|'(?:[^'\\\n]|\\[\s\S])*')$/
function unquote(lit) {
    const esc = { n: "\n", t: "\t", r: "\r", b: "\b", f: "\f", v: "\v", "0": "\0" }
    return lit.slice(1, -1).replace(/\\(?:u([0-9a-fA-F]{4})|x([0-9a-fA-F]{2})|([\s\S]))/g,
        (m, u, x, c) => u || x ? String.fromCharCode(parseInt(u || x, 16)) : (esc[c] !== undefined ? esc[c] : c))
}
// Texte d'un littéral « "…" » ou « qsTr("…") » ; undefined si c'est autre chose.
function textOf(value) {
    const m = /^qsTr\(\s*([\s\S]*?)\s*\)$/.exec(value)
    const lit = m ? m[1] : value
    return STRING.test(lit) ? unquote(lit) : undefined
}
// Liste de textes « [qsTr("A"), "B"] » ; undefined si c'est autre chose.
function listOf(value) {
    const r = new Reader(value), out = []
    if (r.s[r.i++] !== "[") return undefined
    for (;;) {
        r.space()
        if (r.s[r.i] === "]") return r.i === r.s.length - 1 ? out : undefined
        const item = r.match(/qsTr\(\s*(?:"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')\s*\)|"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'/y)
        if (!item) return undefined
        out.push(textOf(item))
        r.space()
        if (r.s[r.i] === ",") ++r.i
        else if (r.s[r.i] !== "]") return undefined
    }
}
