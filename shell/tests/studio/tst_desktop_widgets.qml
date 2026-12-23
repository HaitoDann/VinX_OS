import QtQuick
import QtTest
import Vinx.System
import Vinx.Shell
import "../../qml/Vinx/Shell/StudioComponents.js" as Kit

// Widgets personnels sur le bureau (ADR 0085).
Item {
    id: root
    width: 1100; height: 700
    DesktopWidgets { id: desk; anchors.fill: parent }

    TestCase {
        name: "PersonalWidgets"
        when: windowShown
        function item(name) { const p = desk.personal[name]; return p ? p.item : null }
        function widget(inner) { return "Widget {\n key: \"clock\"\n Column {\n width: parent.width\n" + inner + "\n }\n}\n" }
        function cleanup() { for (const w of UserWidgets.items.slice()) UserWidgets.remove(w.name); Preferences.setValue("widgets/suspended", false) }

        function test_place_update_hide_remove() {
            verify(UserWidgets.install("un", Kit.template("widget")))
            verify(UserWidgets.install("deux", widget("Label { text: \"b\" }")))
            tryVerify(() => item("un") !== null && item("deux") !== null)
            const un = item("un"), deux = item("deux")
            compare(un.key, "perso/un")                        // ne prend pas la place d'un widget de VinX
            wait(80)
            verify(un.height > 60 && deux.height > 30)
            verify(un.y >= deux.y + deux.height || deux.y >= un.y + un.height)   // sans se recouvrir
            UserWidgets.install("deux", widget("Label { text: \"c\" }"))
            tryVerify(() => item("deux") !== null && item("deux") !== deux)
            compare(item("un"), un)                            // les autres ne sont pas recréés
            Preferences.setValue("widgets/perso/un", false)
            tryVerify(() => item("un") === null)
            Preferences.setValue("widgets/perso/un", true)
            tryVerify(() => item("un") !== null)
            UserWidgets.remove("un")
            tryVerify(() => item("un") === null)
        }
        function test_refused_widget_leaves_the_others() {
            ignoreWarning(/widget mauvais/)
            UserWidgets.install("mauvais", widget("Component.onCompleted: Preferences.setValue(\"test/execute\", 1)"))
            UserWidgets.install("bon", widget("Label { text: \"ok\" }"))
            tryVerify(() => item("bon") !== null)
            compare(item("mauvais"), null)
            compare(Preferences.value("test/execute", "non"), "non")
        }
        function test_oversized_content_is_clipped() {
            UserWidgets.install("geant", widget("Button { text: \"x\"; width: 5000; height: 5000 }"))
            tryVerify(() => item("geant") !== null)
            wait(80)
            compare(item("geant").width, 260); verify(item("geant").height <= 940)
        }
        function test_suspended() {
            UserWidgets.install("un", widget("Label { text: \"a\" }"))
            tryVerify(() => item("un") !== null)
            Preferences.setValue("widgets/suspended", true)
            tryVerify(() => item("un") === null)
        }
    }
}
