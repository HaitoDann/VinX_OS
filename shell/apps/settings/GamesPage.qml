import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Jeux (ADR 0073) : manettes (batterie, test des boutons), énergie, Mode Jeu, carte graphique.
// Les manettes utilisent les pilotes du noyau Linux (xpad, hid-playstation, hid-nintendo…) : VinX
// affiche ce qu'ils exposent, sans rien installer ni remapper (les jeux et Steam s'en chargent).
Column {
    id: page
    width: parent ? parent.width : 600
    spacing: Theme.space2
    property string profile: ""
    property var pressed: ({})
    property var testButtons: []
    onVisibleChanged: {
        if (visible) { profile = Session.capture("powerprofilesctl", ["get"]).trim(); Gaming.refresh(); if (!Drivers.scanned && !Drivers.scanning) Drivers.scan() }
        else Gaming.stopTest()
    }
    Connections {
        target: Gaming
        function onButtonChanged(index, down) { const p = Object.assign({}, page.pressed); p[index] = down; page.pressed = p }
    }
    function startTest(path) {
        if (Gaming.testing === path) { Gaming.stopTest(); return }
        testButtons = Gaming.buttons(path)
        pressed = ({})
        Gaming.startTest(path)
    }

    Label { text: qsTr("Manettes"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; topPadding: Theme.space2 }
    SettingsRow {
        visible: Gaming.gamepads.length === 0
        title: qsTr("Aucune manette branchée")
        description: qsTr("Branchez-la en USB, ou associez-la dans Paramètres → Bluetooth. Xbox, PlayStation, Nintendo Switch et la plupart des manettes génériques sont reconnues par Linux sans pilote à installer.")
    }
    Repeater {
        model: Gaming.gamepads
        Column {
            required property var modelData
            width: page.width
            spacing: Theme.space2
            SettingsRow {
                title: modelData.name
                description: (modelData.bus === "bluetooth" ? qsTr("Bluetooth") : qsTr("USB")) + " · "
                             + (modelData.battery >= 0 ? qsTr("batterie %1 %").arg(modelData.battery) + (modelData.charging ? qsTr(" (en charge)") : "") : qsTr("batterie non communiquée"))
                Button {
                    objectName: "testButton"
                    text: Gaming.testing === modelData.path ? qsTr("Arrêter le test") : qsTr("Tester les boutons")
                    onClicked: page.startTest(modelData.path)
                }
            }
            // Test : chaque bouton s'allume quand on l'appuie.
            Flow {
                visible: Gaming.testing === modelData.path
                width: parent.width; spacing: 8
                leftPadding: Theme.space3
                Repeater {
                    model: page.testButtons
                    Rectangle {
                        required property var modelData
                        width: Math.max(36, keyLabel.implicitWidth + 16); height: 36; radius: 18
                        color: page.pressed[modelData.index] ? Theme.accent : Theme.surfaceHover
                        border.width: 1; border.color: Theme.border
                        Label { id: keyLabel; anchors.centerIn: parent; text: modelData.label; font.weight: Font.DemiBold
                                color: page.pressed[modelData.index] ? Theme.accentText : Theme.text }
                    }
                }
            }
        }
    }

    Label { text: qsTr("Pendant le jeu"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; topPadding: Theme.space3 }
    SettingsRow {
        title: qsTr("Mode Jeu automatique")
        description: qsTr("Quand un jeu passe en plein écran : bulles en pause, touche Méta seule ignorée. Tout revient à la sortie.")
        Switch { checked: win.on("gaming/auto", true); onToggled: (c) => Preferences.setValue("gaming/auto", c) }
    }
    SettingsRow {
        title: qsTr("Profil Performances pendant le jeu")
        description: qsTr("Passe l'énergie en Performances le temps de la partie, puis revient au profil d'avant.")
        Switch { checked: win.on("gaming/performance", true); onToggled: (c) => Preferences.setValue("gaming/performance", c) }
    }
    SettingsRow {
        visible: page.profile !== ""
        title: qsTr("Profil d'énergie actuel")
        SegmentedControl {
            readonly property var values: ["power-saver", "balanced", "performance"]
            model: [qsTr("Économie"), qsTr("Équilibré"), qsTr("Performances")]
            currentIndex: Math.max(0, values.indexOf(page.profile))
            onActivated: (i) => { Session.run("powerprofilesctl", ["set", values[i]]); page.profile = values[i] }
        }
    }
    SettingsRow {
        title: qsTr("Superposition de jeu")
        description: qsTr("Méta+G par-dessus le jeu : volume, capture, températures, batterie des manettes.")
    }

    Label { text: qsTr("Carte graphique"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; topPadding: Theme.space3 }
    Repeater {
        model: Drivers.devices.filter(d => d.category === qsTr("Graphique"))
        SettingsRow {
            required property var modelData
            title: modelData.name
            description: Drivers.suggestions.length > 0 ? qsTr("Des pilotes ou micrologiciels sont proposés : voir Pilotes.") : qsTr("Pilote du noyau en service ; rien à installer.")
            Button { text: qsTr("Pilotes"); onClicked: win.page = "drivers" }
        }
    }
    SettingsRow {
        visible: Drivers.scanned && !Drivers.devices.some(d => d.category === qsTr("Graphique"))
        title: qsTr("Carte graphique non détectée")
    }
}
