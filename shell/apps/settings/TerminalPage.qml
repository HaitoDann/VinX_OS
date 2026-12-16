import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Paramètres → Terminal : shell ouvert par le Terminal VinX, bash ou VXS (ADR 0081).
// Le shell de connexion du compte n'est pas changé : bash reste en place pour la session et ssh.
Column {
    id: page
    spacing: Theme.space2
    property int rev: 0
    readonly property bool vxsInstalled: { rev; return Session.fileExists("/usr/bin/vxs") }
    readonly property bool useVxs: { rev; return String(Preferences.value("terminal/shell", "bash")) === "vxs" }
    onVisibleChanged: if (visible) rev++

    SettingsRow {
        title: qsTr("Shell du Terminal")
        description: page.vxsInstalled
            ? qsTr("Langage des commandes dans les nouveaux onglets du Terminal VinX.")
            : qsTr("VXS n'est pas installé. Installez le paquet « vxs » pour le choisir.")
        SegmentedControl {
            model: ["Bash", "VXS"]
            enabled: page.vxsInstalled
            currentIndex: page.useVxs && page.vxsInstalled ? 1 : 0
            onActivated: (i) => { Preferences.setValue("terminal/shell", i === 1 ? "vxs" : "bash"); page.rev++ }
        }
    }
    Label {
        width: parent.width; wrapMode: Text.WordWrap; topPadding: Theme.space2
        text: qsTr("Bash est le shell classique de Linux, compatible avec tous les scripts et tutoriels.") + " "
            + qsTr("VXS est le shell de VinX : valeurs typées, aide en français, permissions déclarées par script et simulation (--dry-run). Tapez « help » pour commencer.")
        level: Label.Secondary; font.pixelSize: Theme.fsSm
    }
    Label {
        width: parent.width; wrapMode: Text.WordWrap
        text: qsTr("Ce choix ne concerne que le Terminal VinX : la session, les scripts du système et les connexions à distance continuent d'utiliser bash.")
        level: Label.Tertiary; font.pixelSize: Theme.fsSm
    }
}
