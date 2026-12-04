import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Aide-mémoire des raccourcis (ADR 0072) : Méta+F1, « ? » dans la recherche ou action « Raccourcis
// clavier ». La liste vient des raccourcis de Paramètres → Clavier (choix de l'utilisateur compris),
// complétée des raccourcis fixes de KWin et de VinX.
FocusScope {
    id: panel
    width: 760
    height: content.height
    signal done()
    property var groups: []

    function pretty(k) {
        return String(k).split("\t")[0].replace(/Meta/g, qsTr("Méta")).replace(/Shift/g, qsTr("Maj")).replace(/Print/g, qsTr("Impr. écran"))
                        .replace(/Left/g, "←").replace(/Right/g, "→").replace(/Up/g, "↑").replace(/Down/g, "↓").replace(/Esc$/g, qsTr("Échap"))
    }
    function reset() {
        const fixed = {
            [qsTr("Fenêtres")]: [
                { label: qsTr("Changer de fenêtre"), keys: "Alt+Tab" },
                { label: qsTr("Moitié gauche / droite"), keys: "Meta+Left" },
                { label: qsTr("Agrandir"), keys: "Meta+Up" },
                { label: qsTr("Deux tiers à gauche / à droite"), keys: "Meta+Alt+Left" },
                { label: qsTr("Centrer la fenêtre"), keys: "Meta+Alt+C" }
            ],
            [qsTr("Bureau")]: [
                { label: qsTr("Recherche et applications"), keys: "Meta" }
            ],
            [qsTr("Espaces")]: [
                { label: qsTr("Espace suivant / précédent"), keys: "Ctrl+Meta+Right" },
                { label: qsTr("Aller à l'espace 1, 2, 3…"), keys: "Meta+1" },
                { label: qsTr("Vue des espaces"), keys: "Meta+Tab" }
            ]
        }
        const by = {}
        for (const k in fixed) by[k] = fixed[k].slice()
        for (const s of Shortcuts.list()) {
            if (!s.keys) continue
            if (!by[s.section]) by[s.section] = []
            by[s.section].push({ label: s.label, keys: s.keys })
        }
        const order = [qsTr("Bureau"), qsTr("Fenêtres"), qsTr("Espaces"), qsTr("Capture"), qsTr("Applications")]
        const out = order.filter(k => by[k]).map(k => ({ title: k, items: by[k] }))
        for (const k in by) if (order.indexOf(k) < 0) out.push({ title: k, items: by[k] })
        groups = out
        forceActiveFocus()
    }
    Keys.onEscapePressed: done()

    Column {
        id: content
        width: parent.width
        spacing: Theme.space3
        Row {
            spacing: Theme.space2
            Icon { name: "keyboard"; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
            Label { text: qsTr("Raccourcis clavier"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold }
        }
        Flow {
            width: parent.width
            spacing: Theme.space4
            Repeater {
                model: panel.groups
                Column {
                    required property var modelData
                    width: (panel.width - Theme.space4 * 2) / 3
                    spacing: 6
                    Label { text: modelData.title; font.weight: Font.DemiBold; level: Label.Secondary; font.pixelSize: Theme.fsSm }
                    Repeater {
                        model: modelData.items
                        Item {
                            required property var modelData
                            width: parent.width; height: 26
                            Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - keyCap.width - 8; text: modelData.label; elide: Text.ElideRight; font.pixelSize: Theme.fsSm }
                            Rectangle {
                                id: keyCap
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 22; width: keyText.implicitWidth + 12; radius: 5
                                color: Theme.surfaceHover; border.width: 1; border.color: Theme.border
                                Label { id: keyText; anchors.centerIn: parent; text: panel.pretty(modelData.keys); font.pixelSize: Theme.fsXs; font.weight: Font.Medium }
                            }
                        }
                    }
                }
            }
        }
        Label {
            text: qsTr("Modifier ces raccourcis : Paramètres → Clavier. Échap pour fermer.")
            level: Label.Tertiary; font.pixelSize: Theme.fsXs
        }
    }
}
