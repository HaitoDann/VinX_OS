import QtQuick
import QtTest
import "../../qml/Vinx/Shell/StudioDocument.js" as Doc
import "../../qml/Vinx/Shell/StudioComponents.js" as Kit

// VinX Studio (ADR 0084) : lecture et écriture du QML, déplacements, aperçu sans code.
TestCase {
    name: "StudioDocument"

    function error(text) { try { Doc.parse(text); return null } catch (e) { return e } }

    function test_templates_are_stable() {
        for (const kind of ["page", "widget"]) {
            const t = Kit.template(kind)
            compare(Doc.write(Doc.parse(t)), t)
            compare(Kit.codeIn(Doc.parse(t)).length, 0)
        }
    }

    // Tout ce que le Studio ne connaît pas survit à une réécriture, dans l'ordre.
    function test_unknown_code_is_kept() {
        const src = "// tête\nimport QtQuick\n\nColumn {\n"
            + "    id: page\n    property var list: ({ a: 1, b: \"}\" })\n    signal done(int code)\n"
            + "    readonly property bool wide: width > 600\n        && height > 10\n"
            + "    function go(a) { if (a) { return /[}\\/]/.test(a) } }\n"
            + "    // commentaire\n    font { pixelSize: 12 }\n"
            + "    Behavior on x { NumberAnimation {} }\n"
            + "    onWidthChanged: {\n        go(1)\n    }\n"
            + "    Repeater { model: 3; Label { text: `a ${1 + 1} }` } }\n}\n"
        const doc = Doc.parse(src), out = Doc.write(doc)
        for (const part of ["// tête", "property var list: ({ a: 1, b: \"}\" })", "signal done(int code)", "&& height > 10",
                            "return /[}\\/]/.test(a)", "// commentaire", "font { pixelSize: 12 }", "Behavior on x { NumberAnimation {} }",
                            "        go(1)\n    }", "`a ${1 + 1} }`"])
            verify(out.indexOf(part) >= 0, part)
        compare(Doc.write(Doc.parse(out)), out)
        compare(Doc.children(doc.root).length, 1)
    }

    function test_values_end_where_they_should() {
        const doc = Doc.parse("Item { a: 1; b: x ? \"y\"\n : \"z\"\n c: 2 // fin\n d: [1,\n 2]\n e: 10 / 2 / 1\n Label {} }")
        const n = doc.root
        compare(Doc.get(n, "a"), "1"); compare(Doc.get(n, "b"), "x ? \"y\"\n : \"z\""); compare(Doc.get(n, "c"), "2")
        compare(Doc.get(n, "d"), "[1,\n 2]"); compare(Doc.get(n, "e"), "10 / 2 / 1")
        compare(Doc.children(n).length, 1)
    }

    function test_errors_have_a_line() {
        compare(error("import QtQuick\nColumn {\n  Label { text: \"a\n}\n}").line, 3)
        verify(error("Column {") !== null)
        verify(error("") !== null)
        verify(error("Column { } Row { }") !== null)
        verify(error("Column { width }") !== null)
        verify(error("Column { width: }") !== null)
    }

    function test_texts() {
        for (const t of ["simple", "l'\"été\"", "a\\b", "deux\nlignes", "// pas un commentaire", "qsTr(\"x\")", "$1 {}"])
            compare(Doc.textOf(Kit.encode("text", t)), t)
        compare(Doc.textOf("'d\\u00e9j\\'a'"), "déj'a")
        compare(Doc.textOf("\"a\" + b"), undefined)
        compare(Doc.listOf("[qsTr(\"A, B\"), 'c']").join("|"), "A, B|c")
        compare(Doc.listOf("[a]"), undefined)
    }

    function tree() { return Doc.parse("Column { Row { Button {} Switch {} } Label {} Row { Icon {} } }") }
    function types(doc) { const w = n => n.type[0] + (Doc.children(n).length ? "(" + Doc.children(n).map(w).join("") + ")" : ""); return w(doc.root) }

    function test_move_data() {
        return [
            { tag: "vers le bas", from: [0], to: [], index: 2, path: "1", out: "C(LR(BS)R(I))" },
            { tag: "vers le haut", from: [2], to: [], index: 0, path: "0", out: "C(R(I)R(BS)L)" },
            { tag: "même place", from: [1], to: [], index: 1, path: "1", out: "C(R(BS)LR(I))" },
            { tag: "autre parent décalé", from: [1], to: [2], index: 0, path: "1,0", out: "C(R(BS)R(LI))" },
            { tag: "vers la racine", from: [0, 0], to: [], index: 3, path: "3", out: "C(R(S)LR(I)B)" }
        ]
    }
    function test_move(d) {
        const doc = tree(), p = Doc.move(doc, d.from, d.to, d.index)
        compare(p.join(), d.path); compare(types(doc), d.out)
    }
    function test_move_refused() {
        const doc = tree()
        compare(Doc.move(doc, [], [0], 0), null)
        compare(Doc.move(doc, [0], [0], 0), null)
        compare(types(doc), "C(R(BS)LR(I))")
    }

    function test_setting_round_trip() {
        for (const [type, def] of [["Switch", "true"], ["Slider", "50"], ["SegmentedControl", "1"]]) {
            const n = Kit.create(type), prop = Kit.find(type).setting.prop
            Doc.set(n, prop, def)
            Kit.bindSetting(n, "studio/essai")
            const back = Doc.parse(Doc.writeNode(n, "")).root
            compare(Kit.settingOf(back).key, "studio/essai"); compare(Kit.settingOf(back).def, def)
            compare(Kit.codeIn({ imports: [], root: back }).length, 0)
            Kit.bindSetting(back, "")
            compare(Doc.get(back, prop), def)
            compare(Kit.settingOf(back), null); compare(Doc.get(back, Kit.find(type).setting.on), undefined)
        }
    }

    // L'aperçu d'un fichier reçu ne lance rien sans accord.
    function test_preview_never_runs_code() {
        for (const v of ["Session.run(\"x\")", "Theme.dark = true", "Theme.x++", "(function(){})()", "Theme.accents.push(1)", "parent.destroy()",
                         "`${Session.run()}`", "Qt.quit()", "parent[\"x\"]", "eval(\"1\")", "\"a\" + Session.user", "parent.width -- 1", "Label.Primary.x()", "qsTr(Session.x)"])
            verify(!Kit.isSafe(v), v)
        for (const v of ["1", "-2.5", "true", "\"a // b\"", "qsTr(\"a\")", "Theme.space2 * 2", "parent ? parent.width : 600", "Label.Secondary",
                         "Math.max(1, parent.width / 2)", "[\"a\", qsTr(\"b\")]"])
            verify(Kit.isSafe(v), v)
        const doc = Doc.parse("import Evil\nColumn {\n function f() { Session.a() }\n Component.onCompleted: Session.b()\n width: Session.c()\n"
                              + "Label { text: \"ok\"; onTextChanged: Session.d() }\n Timer { running: true; onTriggered: Session.e() }\n}")
        const out = Kit.preview(doc, false)
        verify(out.indexOf("Session") < 0, out); verify(out.indexOf("Evil") < 0); verify(out.indexOf("Timer {") < 0)
        verify(out.indexOf("\"ok\"") > 0)
        compare(Kit.codeIn(doc).length, 7)
        verify(Kit.preview(doc, true).indexOf("Session.d()") > 0)
    }

    // Même avec l'accord, l'aperçu n'écrit pas dans les vraies préférences.
    function test_preview_does_not_touch_settings() {
        const n = Kit.create("Switch"); Kit.bindSetting(n, "dock/islands")
        verify(Kit.preview({ imports: [], root: n }, true).indexOf("Preferences") < 0)
    }

    function test_place() {
        const page = Doc.parse(Kit.template("page"))
        compare(JSON.stringify(Kit.placeFor(page, [], "Label")), "{\"parent\":[],\"index\":2}")
        compare(JSON.stringify(Kit.placeFor(page, [0], "ListRow")), "{\"parent\":[],\"index\":1}")
        compare(JSON.stringify(Kit.placeFor(page, [1, 0], "Button")), "{\"parent\":[],\"index\":2}")   // ligne déjà pleine
        const w = Doc.parse(Kit.template("widget"))
        compare(JSON.stringify(Kit.placeFor(w, [], "Label")), "{\"parent\":[0],\"index\":2}")
    }

    function test_answer() {
        compare(Kit.fromAnswer("Voici :\n```qml\nItem {}\n```\nVoilà."), "Item {}\n")
        compare(Kit.fromAnswer("Item {}"), "Item {}")
    }

    // Widgets du bureau : rien d'autre que le catalogue, et des gestionnaires exactement connus.
    function widget(inner) { return "import QtQuick\nWidget {\n key: \"a\"\n Column {\n" + inner + "\n }\n}\n" }
    function test_desktop_refuses_code() {
        compare(Kit.refusal(Kit.template("widget")), "")
        for (const bad of ["Timer { running: true }", "Label { text: Session.user }", "Label { onTextChanged: Session.x() }", "function f() {}",
                           "Label { text: \"<img src='http://x/y.png'>\" }", "Label { text: \"\\u003cimg src='http://x'>\" }",
                           "Label { text: \"\\u{3c}img src='http://x'>\" }", "Label { text: \"\\074img src='http://x'>\" }",
                           "SegmentedControl { model: [\"<img src='http://x'>\", \"b\"] }",
                           "Switch { checked: Preferences.revision >= 0 && String(Preferences.value(\"a/b\", true)) === \"true\"; onToggled: Session.run(\"x\") }",
                           "Switch { checked: Preferences.revision >= 0 && String(Preferences.value(\"a/b\", true)) === \"true\"; onToggled: (on) => Preferences.setValue(\"c/d\", on) }"])
            verify(Kit.refusal(widget(bad)) !== "", bad)
        verify(Kit.refusal(Kit.template("page")) !== "")
        verify(Kit.refusal("Widget {") !== "")
        verify(Kit.refusal("import Autre\n" + Kit.template("widget")) !== "")
        verify(Kit.refusal(widget(new Array(200).join("Label {}\n"))) !== "")
    }
    function test_desktop_keeps_settings_and_owns_the_key() {
        const n = Kit.create("Switch"); Kit.bindSetting(n, "demo/on")
        const out = Kit.desktop(widget(Doc.writeNode(n, "")), "perso/x")
        verify(out.indexOf("Preferences.setValue(\"demo/on\", on)") > 0)
        verify(out.indexOf("key: \"perso/x\"") > 0); verify(out.indexOf("key: \"a\"") < 0)
    }
}
