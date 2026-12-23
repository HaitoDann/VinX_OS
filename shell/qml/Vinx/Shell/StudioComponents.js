.pragma library
// Partagé par VinX Studio, le bureau (widgets personnels, ADR 0085) et Paramètres.
.import "StudioDocument.js" as Doc
// VinX Studio (ADR 0084) : composants proposés, leurs propriétés, et le texte QML qui en découle.
// Ajouter un composant = une entrée dans « components ».
//
// Propriété : { name, label, type } avec type = text | bool | number | icon | list | enum.
//   def : valeur QML du composant quand la propriété est absente ; options (enum) : [{ v: QML, t: texte }].
//   data: true : le champ peut aussi afficher une donnée du système (voir « sources »).
// setting : le contrôle peut être lié à une préférence VinX (~/.config/vinx/shell.ini).

const gaps = [{ v: "0", t: "0" }, { v: "Theme.space1", t: "4" }, { v: "Theme.space2", t: "8" }, { v: "Theme.space3", t: "12" },
              { v: "Theme.space4", t: "16" }, { v: "Theme.space5", t: "24" }]
const colors = [{ v: "Theme.text", t: qsTr("Texte") }, { v: "Theme.textSecondary", t: qsTr("Discret") },
                { v: "Theme.accentForeground", t: qsTr("Accent") }, { v: "Theme.danger", t: qsTr("Danger") }]
const sizes = [{ v: "Theme.fsXs", t: qsTr("Légende") }, { v: "Theme.fsMd", t: qsTr("Texte") }, { v: "Theme.fsHeading", t: qsTr("Groupe") },
               { v: "Theme.fsXl", t: qsTr("Titre") }, { v: "Theme.fsTitle", t: qsTr("Page") }, { v: "Theme.fsDisplay", t: qsTr("Géant") }]
const weights = [{ v: "Font.Light", t: qsTr("Fin") }, { v: "Font.Normal", t: qsTr("Normal") }, { v: "Font.Medium", t: qsTr("Moyen") },
                 { v: "Font.DemiBold", t: qsTr("Gras") }]
const levels = [{ v: "Label.Primary", t: qsTr("Principal") }, { v: "Label.Secondary", t: qsTr("Secondaire") }, { v: "Label.Tertiary", t: qsTr("Discret") }]

const components = [
    { type: "ListRow", name: qsTr("Ligne de réglage"), icon: "list", group: qsTr("Disposition"), flow: "slot",
      about: "ligne de réglage groupée : intitulé à gauche, un seul contrôle enfant à droite",
      start: [["title", "qsTr", qsTr("Nouveau réglage")]],
      props: [{ name: "title", label: qsTr("Intitulé"), type: "text", def: "\"\"" }, { name: "description", label: qsTr("Description"), type: "text", def: "\"\"", data: true }] },
    { type: "Column", name: qsTr("Colonne"), icon: "table", group: qsTr("Disposition"), flow: "column",
      about: "empile ses enfants de haut en bas",
      start: [["width", "raw", "parent.width"], ["spacing", "raw", "Theme.space2"]],
      props: [{ name: "spacing", label: qsTr("Écart"), type: "enum", def: "0", options: gaps }] },
    { type: "Row", name: qsTr("Rangée"), icon: "split-l", group: qsTr("Disposition"), flow: "row",
      about: "aligne ses enfants de gauche à droite",
      start: [["spacing", "raw", "Theme.space2"]],
      props: [{ name: "spacing", label: qsTr("Écart"), type: "enum", def: "0", options: gaps }] },

    { type: "Label", name: qsTr("Texte"), icon: "note", group: qsTr("Contenu"),
      about: "texte à la charte",
      start: [["text", "qsTr", qsTr("Texte")]],
      props: [{ name: "text", label: qsTr("Texte"), type: "text", def: "\"\"", data: true },
              { name: "font.pixelSize", label: qsTr("Taille"), type: "enum", def: "Theme.fsMd", options: sizes },
              { name: "font.weight", label: qsTr("Graisse"), type: "enum", def: "Font.Normal", options: weights },
              { name: "level", label: qsTr("Niveau"), type: "enum", def: "Label.Primary", options: levels }] },
    { type: "ClockLabel", name: qsTr("Heure et date"), icon: "calendar", group: qsTr("Contenu"),
      about: "heure ou date, tenue à jour",
      start: [["font.pixelSize", "raw", "Theme.fsDisplay"], ["font.weight", "raw", "Font.Light"]],
      props: [{ name: "format", label: qsTr("Format"), type: "enum", def: "\"HH:mm\"",
                options: [{ v: "\"HH:mm\"", t: "14:05" }, { v: "\"h:mm AP\"", t: "2:05 PM" }, { v: "\"dddd d MMMM\"", t: qsTr("Jour et date") }, { v: "\"d MMM yyyy\"", t: qsTr("Date courte") }] },
              { name: "font.pixelSize", label: qsTr("Taille"), type: "enum", def: "Theme.fsMd", options: sizes },
              { name: "font.weight", label: qsTr("Graisse"), type: "enum", def: "Font.Normal", options: weights },
              { name: "level", label: qsTr("Niveau"), type: "enum", def: "Label.Primary", options: levels }] },
    { type: "Icon", name: qsTr("Icône"), icon: "image", group: qsTr("Contenu"),
      about: "pictogramme du jeu VinX",
      start: [["name", "raw", "\"vinx\""], ["width", "raw", "24"], ["height", "raw", "24"], ["color", "raw", "Theme.text"]],
      props: [{ name: "name", label: qsTr("Dessin"), type: "icon", def: "\"\"" },
              { name: "width", label: qsTr("Largeur"), type: "number", def: "0", min: 8, max: 256 },
              { name: "height", label: qsTr("Hauteur"), type: "number", def: "0", min: 8, max: 256 },
              { name: "color", label: qsTr("Couleur"), type: "enum", def: "", options: colors }] },

    { type: "Button", name: qsTr("Bouton"), icon: "bolt", group: qsTr("Contrôles"),
      about: "bouton texte ; un seul Button.Primary par écran",
      start: [["text", "qsTr", qsTr("Bouton")]],
      props: [{ name: "text", label: qsTr("Texte"), type: "text", def: "\"\"" },
              { name: "variant", label: qsTr("Style"), type: "enum", def: "Button.Secondary",
                options: [{ v: "Button.Primary", t: qsTr("Principal") }, { v: "Button.Secondary", t: qsTr("Normal") }, { v: "Button.Ghost", t: qsTr("Discret") }] },
              { name: "iconName", label: qsTr("Icône"), type: "icon", def: "\"\"" },
              { name: "pill", label: qsTr("Bouts ronds"), type: "bool", def: "false" }] },
    { type: "IconButton", name: qsTr("Bouton icône"), icon: "plus", group: qsTr("Contrôles"),
      about: "bouton rond avec une icône ; toolTip = nom lu à voix haute",
      start: [["iconName", "raw", "\"plus\""], ["toolTip", "qsTr", qsTr("Ajouter")]],
      props: [{ name: "iconName", label: qsTr("Icône"), type: "icon", def: "\"\"" }, { name: "toolTip", label: qsTr("Nom (accessibilité)"), type: "text", def: "\"\"" },
              { name: "flat", label: qsTr("Sans fond"), type: "bool", def: "false" }] },
    { type: "Switch", name: qsTr("Interrupteur"), icon: "controls", group: qsTr("Contrôles"),
      about: "marche / arrêt",
      setting: { prop: "checked", on: "onToggled", arg: "on", kind: "bool" },
      props: [{ name: "checked", label: qsTr("Activé"), type: "bool", def: "false" }] },
    { type: "Slider", name: qsTr("Curseur"), icon: "sliders", group: qsTr("Contrôles"),
      about: "valeur entre from et to",
      setting: { prop: "value", on: "onMoved", arg: "v", kind: "number" },
      start: [["from", "raw", "0"], ["to", "raw", "100"], ["value", "raw", "50"]],
      props: [{ name: "from", label: qsTr("Minimum"), type: "number", def: "0" }, { name: "to", label: qsTr("Maximum"), type: "number", def: "1" },
              { name: "value", label: qsTr("Valeur"), type: "number", def: "0" },
              { name: "width", label: qsTr("Largeur"), type: "number", def: "200", min: 60, max: 600 }] },
    { type: "SegmentedControl", name: qsTr("Choix"), icon: "grid", group: qsTr("Contrôles"),
      about: "un choix parmi quelques options (2 à 4)",
      setting: { prop: "currentIndex", on: "onActivated", arg: "i", kind: "number" },
      start: [["model", "list", [qsTr("Petit"), qsTr("Moyen"), qsTr("Grand")]]],
      props: [{ name: "model", label: qsTr("Options (une par ligne)"), type: "list", def: "[]" },
              { name: "currentIndex", label: qsTr("Option choisie (0 = première)"), type: "number", def: "0", min: 0, max: 9 }] },
    { type: "Tile", name: qsTr("Tuile"), icon: "wifi", group: qsTr("Contrôles"),
      about: "tuile du centre de contrôle : icône, titre, état",
      start: [["iconName", "raw", "\"moon\""], ["title", "qsTr", qsTr("Tuile")], ["subtitle", "qsTr", qsTr("Activée")]],
      props: [{ name: "iconName", label: qsTr("Icône"), type: "icon", def: "\"\"" }, { name: "title", label: qsTr("Titre"), type: "text", def: "\"\"" },
              { name: "subtitle", label: qsTr("État"), type: "text", def: "\"\"", data: true }, { name: "checked", label: qsTr("Activée"), type: "bool", def: "false" }] }
]
// Racine d'un widget du bureau (Vinx.Shell) : non proposée dans la palette.
const widget = { type: "Widget", name: qsTr("Widget"), icon: "grid", flow: "slot", about: "racine d'un widget du bureau (260 px de large)",
                 props: [{ name: "key", label: qsTr("Identifiant"), type: "text", def: "\"\"", plain: true }] }
// Paramètres écrit « SettingsRow » : même composant que ListRow.
const aliases = { SettingsRow: "ListRow" }

// Données du système utilisables dans un texte.
const sources = [
    { name: qsTr("Batterie"), v: "Battery.present ? Battery.percentage + \" %\" : \"—\"" },
    { name: qsTr("Réseau"), v: "Network.connected ? Network.connectionName : \"—\"" },
    { name: qsTr("Volume"), v: "Math.round(Audio.volume * 100) + \" %\"" },
    { name: qsTr("Musique en cours"), v: "Media.available ? Media.title : \"—\"" }
]

function find(type) {
    const t = aliases[type] || type
    return t === "Widget" ? widget : components.find(c => c.type === t) || null
}
function propOf(def, name) { return def.props.find(p => p.name === name) || null }

function encode(kind, value, plain) {
    if (kind === "text" || kind === "qsTr") return plain || value === "" ? Doc.quote(value) : "qsTr(" + Doc.quote(value) + ")"
    if (kind === "list") return "[" + value.map(v => "qsTr(" + Doc.quote(v) + ")").join(", ") + "]"
    if (kind === "icon") return Doc.quote(value)
    return String(value)
}
function create(type) {
    const def = find(type)
    return { type: def.type, members: (def.start || []).map(s => ({ k: "prop", name: s[0], value: encode(s[1], s[2]) })) }
}

// ---------- Préférences ----------
function settingOf(node) {
    const def = find(node.type)
    if (!def || !def.setting) return null
    const v = Doc.get(node, def.setting.prop) || ""
    const m = /^Preferences\.revision >= 0 && String\(Preferences\.value\("([\w\/.-]+)", (true|false)\)\) === "true"$/.exec(v)
           || /^Preferences\.revision >= 0 \? Number\(Preferences\.value\("([\w\/.-]+)", (-?[\d.]+)\)\) : -?[\d.]+$/.exec(v)
    // Le gestionnaire doit être exactement celui que le Studio écrit : tout autre est du code.
    return m && Doc.get(node, def.setting.on) === handler(def.setting, m[1]) ? { key: m[1], def: m[2] } : null
}
function handler(s, key) { return "(" + s.arg + ") => Preferences.setValue(\"" + key + "\", " + s.arg + ")" }
// Lie le contrôle à une préférence ; clé vide : le contrôle redevient indépendant.
function bindSetting(node, key) {
    const s = find(node.type).setting, old = settingOf(node)
    let def = old ? old.def : Doc.get(node, s.prop)
    if (s.kind === "bool" ? !/^(true|false)$/.test(def) : !/^-?\d+(\.\d+)?$/.test(def)) def = s.kind === "bool" ? "false" : "0"
    if (key === "") {
        Doc.set(node, s.prop, def)
        if (old) Doc.set(node, s.on, undefined)
        return
    }
    Doc.set(node, s.prop, s.kind === "bool"
        ? "Preferences.revision >= 0 && String(Preferences.value(\"" + key + "\", " + def + ")) === \"true\""
        : "Preferences.revision >= 0 ? Number(Preferences.value(\"" + key + "\", " + def + ")) : " + def)
    Doc.set(node, s.on, handler(s, key))
}
function isKey(key) { return /^[a-zA-Z][\w-]*(\/[\w.-]+)+$/.test(key) }

// ---------- Aperçu ----------
// Expression sans effet : littéraux, jetons du thème, énumérations, dimensions du parent, calculs.
function isSafe(value) {
    if (sources.some(s => s.v === value)) return true
    // Un texte avec « < » serait lu comme du HTML : <img src="http…"> irait chercher une image distante.
    // Les échappements que unquote() ne lit pas (\u{…}, octal) sont refusés aussi.
    const texts = value.match(/"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'/g) || []
    if (texts.some(t => Doc.unquote(t).indexOf("<") >= 0 || /\\(?:u\{|\d)/.test(t))) return false
    if (Doc.listOf(value)) return true
    let bare = value.replace(/"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'/g, "0")
    bare = bare.replace(/\bqsTr\(\s*0\s*\)/g, "0").replace(/\bTheme\.[a-z]\w*\b(?!\s*[(.\[])/g, "0")
               .replace(/\b(?:Label|Button|Surface|Font|Text|Qt|Icon)\.[A-Z]\w*\b(?!\s*[(.\[])/g, "0")
               .replace(/\bparent\.(?:width|height|spacing)\b(?!\s*[(.\[])/g, "0").replace(/\b(?:parent|true|false)\b(?!\s*[(.\[])/g, "0")
               .replace(/\bMath\.(?:min|max|round|floor|ceil)\(/g, "(").replace(/[!=]==?|[<>]=/g, "<")
    return !/\+\+|--|\/\/|\/\*|0\s*\(/.test(bare) && /^[\s\d.+\-*\/%()?:<>!&|,]+$/.test(bare)
}
// Ce que l'aperçu n'exécute pas sans accord : liste de { path, what }.
function codeIn(doc) {
    const out = []
    const walk = (node, path) => {
        const def = find(node.type), setting = settingOf(node)
        if (!def) out.push({ path: path, what: node.type })
        node.members.forEach(m => {
            if (m.k === "raw") out.push({ path: path, what: m.text.split("\n")[0].slice(0, 60) })
            if (m.k !== "prop" || m.name === "id") return
            if (setting && (m.name === def.setting.prop || m.name === def.setting.on)) return
            if (/(^|\.)on[A-Z]/.test(m.name) || !isSafe(m.value)) out.push({ path: path, what: m.name })
        })
        Doc.children(node).forEach((c, i) => walk(c, path.concat([i])))
    }
    walk(doc.root, [])
    // Tout import hors VinX et Qt Quick de base demande aussi l'accord.
    doc.imports.forEach(i => { if (!/^(QtQuick|QtQml|QtQuick\.Shapes|Vinx\.(Theme|Controls|System|Shell))(\s+[\d.]+)?$/.test(i)) out.push({ path: [], what: "import " + i }) })
    return out
}
// QML de l'aperçu : même document, chaque nœud marqué (objectName) pour retrouver sa position.
// Les contrôles liés à une préférence prennent leur valeur par défaut : l'aperçu ne change aucun réglage.
// editing : les conteneurs vides reçoivent une zone de dépôt visible.
function preview(doc, allowCode, editing) {
    const body = (node, path) => {
        const def = find(node.type), setting = settingOf(node)
        const mark = "objectName: \"studio:" + path.join(".") + "\"\n"
        if (!def && !allowCode) return "StudioCode { " + mark + "name: " + Doc.quote(node.type) + " }\n"
        const root = def === widget
        let out = (root ? "StudioWidget" : def ? def.type : node.type) + " {\n" + mark
        let i = 0
        node.members.forEach(m => {
            if (m.k === "node") { out += body(m.node, path.concat([i++])); return }
            if (m.k === "raw") { if (allowCode) out += m.text + "\n"; return }
            if (m.k !== "prop" || m.name === "objectName" || (root && m.name !== "padding")) return
            if (setting && m.name === def.setting.on) return
            if (setting && m.name === def.setting.prop) { out += m.name + ": " + setting.def + "\n"; return }
            if (allowCode || (m.name !== "id" && !/(^|\.)on[A-Z]/.test(m.name) && isSafe(m.value))) out += m.name + ": " + m.value + "\n"
        })
        if (editing && def && (def.flow === "column" || def.flow === "row") && i === 0) out += "StudioEmpty {}\n"
        return out + "}\n"
    }
    const base = ["QtQuick", "Vinx.Theme", "Vinx.Controls", "Vinx.System"]
    const more = allowCode ? doc.imports.filter(i => base.indexOf(i) < 0) : []
    return base.concat(more).map(i => "import " + i + "\n").join("") + body(doc.root, [])
}

// ---------- Widgets posés sur le bureau (ADR 0085) ----------
// Pourquoi le bureau refuse ce widget ; "" s'il est accepté. Même règle que l'aperçu : aucun code.
function refusal(text) {
    if (text.length > 64 * 1024) return qsTr("Ce widget est trop gros.")
    let doc
    try { doc = Doc.parse(text) } catch (e) {
        if (e.line === undefined) throw e
        return qsTr("Fichier illisible (ligne %1 : %2).").arg(e.line).arg(e.message)
    }
    if (doc.root.type !== "Widget") return qsTr("Ce n'est pas un widget.")
    const count = n => Doc.children(n).reduce((sum, c) => sum + count(c), 1)
    if (count(doc.root) > 150) return qsTr("Ce widget est trop gros.")
    const code = codeIn(doc)
    return code.length ? qsTr("Ce widget contient du code (%1) : le bureau ne l'exécute pas.").arg(code.map(c => c.what).slice(0, 3).join(", ")) : ""
}
// QML chargé par le bureau : réécrit à partir de l'arbre, jamais le texte du fichier. Le contenu est
// rogné : un élément démesuré ne peut ni recouvrir le bureau ni en prendre les clics.
function desktop(text, key) {
    const body = node => {
        const def = find(node.type), setting = settingOf(node)
        let out = def.type + " {\n"
        node.members.forEach(m => {
            if (m.k === "node") out += body(m.node)
            else if (m.k === "prop" && ["id", "objectName", "parent", "z"].indexOf(m.name) < 0
                     && (isSafe(m.value) || (setting && (m.name === def.setting.prop || m.name === def.setting.on)))) out += m.name + ": " + m.value + "\n"
        })
        return out + "}\n"
    }
    return ["QtQuick", "Vinx.Theme", "Vinx.Controls", "Vinx.System", "Vinx.Shell"].map(i => "import " + i + "\n").join("")
        + "Widget {\nkey: " + Doc.quote(key) + "\nItem {\nwidth: parent.width; height: Math.min(900, childrenRect.height); clip: true\n"
        + Doc.children(Doc.parse(text).root).map(body).join("") + "}\n}\n"
}
function identifier(doc) { return Doc.textOf(Doc.get(doc.root, "key") || "") || "" }

// ---------- Édition ----------
function accepts(node, type) {
    const def = find(node.type)
    if (!def || !def.flow) return false
    if (def === widget) return Doc.children(node).length === 0 && type !== "ListRow"
    if (def.flow === "slot") return Doc.children(node).length === 0 && ["ListRow", "SettingsRow", "Column"].indexOf(type) < 0
    if (def.flow === "row") return ["ListRow", "SettingsRow", "Column"].indexOf(type) < 0
    return true
}
// Où ajouter un composant depuis la sélection : dedans si possible, sinon juste après.
function placeFor(doc, path, type) {
    for (let p = path.slice(); ; p = p.slice(0, -1)) {
        const n = Doc.nodeAt(doc, p)
        if (n && accepts(n, type)) return { parent: p, index: p.length < path.length ? path[p.length] + 1 : Doc.children(n).length }
        if (!p.length) break
    }
    // Racine pleine (widget) : dans son premier conteneur.
    const i = Doc.children(doc.root).findIndex(c => accepts(c, type))
    return i >= 0 ? { parent: [i], index: Doc.children(Doc.children(doc.root)[i]).length } : null
}
// Ajoute les imports dont le contenu a besoin.
function fixImports(doc) {
    const text = Doc.writeNode(doc.root, "")
    const need = ["QtQuick", "Vinx.Theme", "Vinx.Controls"]
    if (/\b(Preferences|Battery|Network|Audio|Media)\./.test(text)) need.push("Vinx.System")
    if (doc.root.type === "Widget") need.push("Vinx.Shell")
    need.forEach(n => { if (!doc.imports.some(i => i.split(/\s/)[0] === n)) doc.imports.push(n) })
}

function template(kind) {
    const head = "// " + (kind === "widget" ? qsTr("Widget dessiné avec VinX Studio") : qsTr("Page dessinée avec VinX Studio"))
    const doc = Doc.parse(kind === "widget"
        ? "Widget {\n key: \"mon-widget\"\n Column {\n width: parent.width\n spacing: Theme.space1\n"
          + "ClockLabel { font.pixelSize: Theme.fsDisplay; font.weight: Font.Light }\n"
          + "ClockLabel { format: \"dddd d MMMM\"; level: Label.Secondary }\n }\n}"
        : "Column {\n width: parent ? parent.width : 600\n spacing: Theme.space2\n"
          + "Label { text: " + encode("text", qsTr("Nouvelle page")) + "; font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; topPadding: Theme.space2 }\n"
          + "ListRow { title: " + encode("text", qsTr("Premier réglage")) + "; description: " + encode("text", qsTr("Ce que fait ce réglage, en une phrase.")) + "\nSwitch {}\n }\n}")
    doc.head = head
    fixImports(doc)
    return Doc.write(doc)
}

// ---------- Aide-mémoire pour Claude (vinx-studio --guide, « Copier la demande ») ----------
// Écrit en français, langue source du projet ; généré du catalogue, donc toujours à jour.
function guide(icons) {
    let out = "# Écrire un écran VinX en QML (VinX Studio)\n\n"
        + "Le résultat est un seul fichier QML (Qt 6.4 minimum), sans autre import que ceux des exemples.\n\n"
        + "Règles :\n"
        + "- page de Paramètres : racine `Column { width: parent ? parent.width : 600; spacing: Theme.space2 }` ; des `Label` de groupe (`Theme.fsHeading`, `Font.DemiBold`) puis des `ListRow` ;\n"
        + "- widget du bureau : racine `Widget { key: \"identifiant\" }` contenant une seule `Column { width: parent.width }` ; 228 px utiles ;\n"
        + "- jamais de couleur, de taille de police ni d'espacement en dur : uniquement les jetons `Theme.*` ;\n"
        + "- tout texte visible dans `qsTr(\"…\")`, en français ;\n"
        + "- un seul `Button.Primary` par écran ; pas de texte en MAJUSCULES ;\n"
        + "- rester dans les composants ci-dessous : tout autre composant, fonction ou gestionnaire `on…` est du code, que l'aperçu n'exécute qu'avec l'accord de l'utilisateur.\n\n"
        + "Composants (`import Vinx.Controls`) :\n"
    components.concat([widget]).forEach(c => {
        out += "- `" + c.type + "` : " + c.about + ". " + c.props.map(p => "`" + p.name + "`" + (p.type === "enum" ? " (" + p.options.map(o => o.v).join(", ") + ")" : p.type === "list" ? " (liste de textes)" : "")).join(", ") + ".\n"
    })
    out += "\nIcônes (`iconName`, `Icon.name`) : " + icons.join(", ") + ".\n"
        + "\nDonnées du système (`import Vinx.System`), à recopier telles quelles :\n" + sources.map(s => "- `" + s.v + "`\n").join("")
        + "\nLier un contrôle à une préférence VinX (clé « groupe/nom »), écrire exactement :\n```qml\n"
    ;[["Switch", "true"], ["Slider", "50"], ["SegmentedControl", "0"]].forEach(e => {
        const n = { type: e[0], members: [{ k: "prop", name: find(e[0]).setting.prop, value: e[1] }] }
        bindSetting(n, "exemple/cle")
        out += Doc.writeNode(n, "") + "\n"
    })
    return out + "```\n\nExemple de page :\n```qml\n" + template("page") + "```\n\nExemple de widget :\n```qml\n" + template("widget") + "```\n\n"
        + "Vérifier un fichier : `vinx-studio --check fichier.qml` (code 0 si tout va bien). Voir le rendu : `vinx-studio --render image.png fichier.qml`.\n"
}
function request(what, path, text, icons) {
    return guide(icons) + "\n# Demande\n\n" + (what || "Améliore cet écran.") + "\n\n"
        + (path ? "Fichier : `" + path + "` (VinX Studio l'affiche en direct : l'enregistrer suffit).\n\n" : "")
        + "Réponds avec le fichier complet, dans un seul bloc ```qml.\n\n# Fichier actuel\n\n```qml\n" + text + "```\n"
}
// Réponse collée : le dernier bloc ``` s'il y en a un, sinon tout le texte.
function fromAnswer(text) {
    const blocks = String(text).match(/```[^\n]*\n[\s\S]*?```/g)
    return blocks ? blocks[blocks.length - 1].replace(/^```[^\n]*\n/, "").replace(/```$/, "") : String(text)
}
