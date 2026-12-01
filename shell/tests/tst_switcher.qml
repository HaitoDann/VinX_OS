import QtQuick
import QtTest
import Vinx.Theme
import "../kwin/tabbox/org.vinx.switcher/contents/ui"

// Alt+Tab VinX (ADR 0061) : vue testée sans KWin, avec un modèle d'exemple.
TestCase {
    id: tc
    name: "Switcher"
    when: windowShown
    width: 1000; height: 300

    ListModel {
        id: windows
        ListElement { caption: "Fichiers — Documents"; windowId: "1" }
        ListElement { caption: "Rapport — LibreOffice Writer"; windowId: "2" }
        ListElement { caption: "Firefox"; windowId: "3" }
        ListElement { caption: "Thunderbird"; windowId: "4" }
    }
    SwitcherView {
        id: view
        model: windows
        maxWidth: 1000
        width: implicitWidth; height: implicitHeight
        thumbnail: Component { Rectangle { color: Theme.surfaceHover; Text { anchors.centerIn: parent; text: "#" + (parent.parent ? parent.parent.windowId : "") } } }
    }

    function test_layout() {
        compare(view.count, 4)
        verify(view.implicitWidth > 4 * view.cardWidth)
        view.currentIndex = 2
        wait(400)
        // Aperçu pour la vérification visuelle (dossier de construction des tests).
        let saved = false
        view.grabToImage(r => { r.saveToFile("switcher-preview.png"); saved = true })
        tryVerify(() => saved, 2000)
    }
    function test_activated() {
        let got = -1
        view.activated.connect(i => got = i)
        view.activated(3)
        compare(got, 3)
    }
}
