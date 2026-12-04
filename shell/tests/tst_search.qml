import QtQuick
import QtTest
import Vinx.Shell
import "../qml/Vinx/Shell/Calc.js" as Calc
import "../qml/Vinx/Shell/AppStyle.js" as AppStyle

Item {
    width: 800; height: 600
    Search { id: search }

    TestCase {
        name: "VinxSearch"
        when: windowShown

        function test_app_id_normalization() {
            compare(AppStyle.normalizeId("org.vinx.store", ""), "org.vinx.store")
            compare(AppStyle.normalizeId("org.vinx.store.desktop", ""), "org.vinx.store")
            compare(AppStyle.normalizeId("", "applications:firefox-esr.desktop"), "firefox-esr")
            compare(AppStyle.normalizeId("/usr/share/applications/thunderbird.desktop", ""), "thunderbird")
            compare(AppStyle.normalizeId(undefined, undefined), "")
        }

        function test_calc() {
            compare(Calc.evaluate("2+3*4"), 14)
            compare(Calc.evaluate("(2+3)*4"), 20)
            compare(Calc.evaluate("2^10"), 1024)
            compare(Calc.evaluate("-3 + 5"), 2)
            compare(Calc.evaluate("10 / 4"), 2.5)
            compare(Calc.evaluate("1,5 × 2"), 3)
            compare(Calc.evaluate("17 % 5"), 2)
            compare(Calc.evaluate("0.1+0.2"), 0.3)
        }
        function test_calc_rejects_non_math() {
            compare(Calc.evaluate("firefox"), null)
            compare(Calc.evaluate("42"), null)          // un nombre seul n'est pas un calcul
            compare(Calc.evaluate("2+"), null)
            compare(Calc.evaluate("1/0"), null)
            compare(Calc.evaluate("alert(1)"), null)
        }
        function test_results_have_calc_and_web() {
            search.reset()
            search.apps = [{ id: "org.kde.kcalc", name: "KCalc", genericName: "Calculatrice", keywords: "", icon: "" }]
            keyClick("6"); keyClick("*"); keyClick("7")
            compare(search.items[0].title, "= 42")
            compare(search.items[search.items.length - 1].kind, "Web")
        }
        function test_app_matching_and_ranking() {
            search.reset()
            search.apps = [
                { id: "a", name: "Calendrier", genericName: "", keywords: "", icon: "" },
                { id: "b", name: "Tableur", genericName: "Calcul", keywords: "", icon: "" },
                { id: "c", name: "Calculatrice", genericName: "", keywords: "", icon: "" }
            ]
            keyClick("c"); keyClick("a"); keyClick("l"); keyClick("c")
            // Préfixe du nom : meilleur résultat (ADR 0072), puis les autres applications.
            compare(search.items[0].kind, "Meilleur résultat")
            compare(search.items[0].title, "Calculatrice")
            const apps = search.items.filter(i => i.kind === "Applications").map(i => i.title)
            verify(apps.indexOf("Tableur") >= 0)   // correspond via le nom générique
            verify(apps.indexOf("Calendrier") < 0)
        }
        function test_settings_page_and_prefixes() {
            search.reset()
            search.apps = []
            for (const c of "parametre wifi") keyClick(c)
            compare(search.items[0].kind, "Meilleur résultat")
            compare(search.items[0].title, "Réseau et Wi-Fi")
            search.reset()
            for (const c of ">ls") keyClick(c)
            compare(search.items[0].kind, "Commande")
            search.reset()
            for (const c of "?capture") keyClick(c)
            verify(search.items.length > 0)
            compare(search.items[0].kind, "Raccourcis")
        }
        function test_tab_moves_between_groups() {
            search.reset()
            search.apps = [{ id: "a", name: "Wifi Analyzer", genericName: "", keywords: "", icon: "" }]
            for (const c of "wifi") keyClick(c)
            const first = search.items[search.selected].kind
            keyClick(Qt.Key_Tab)
            verify(search.items[search.selected].kind !== first)
        }
        function test_keyboard_selection() {
            search.reset()
            search.apps = [{ id: "a", name: "Alpha", genericName: "", keywords: "", icon: "" },
                           { id: "b", name: "Alphabet", genericName: "", keywords: "", icon: "" }]
            keyClick("a"); keyClick("l")
            compare(search.selected, 0)
            keyClick(Qt.Key_Down)
            compare(search.selected, 1)
            keyClick(Qt.Key_Up)
            compare(search.selected, 0)
        }
    }
}
