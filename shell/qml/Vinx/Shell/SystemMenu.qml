import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell

// Menu VinX (logo en haut à gauche, ADR 0078, maquette 3B) : profil, raccourcis système, puis les
// actions d'alimentation en boutons ronds, chacune avec sa couleur pastel (bleu = sécurité, rouge = éteindre…).
Column {
    id: root
    width: 320
    spacing: 2
    signal done()

    readonly property var me: {
        const list = Accounts.available ? Accounts.users : []
        for (const u of list) if (u.current) return u
        return null
    }
    readonly property string displayName: me && me.realName ? me.realName : (Session.userName || Session.environment("USER"))
    readonly property int updateCount: Updates.count

    function act(what) {
        root.done()
        switch (what) {
        case "about": Session.launch("vinx-settings", ["--page", "about"]); break
        case "updates": Session.launch("vinx-updates"); break
        case "settings": Session.launch("vinx-settings"); break
        case "store": Session.launch("vinx-store"); break
        case "force": Session.launch("vinx-monitor"); break
        case "lock": Session.lock(); break
        case "suspend": Session.suspend(); break
        case "logout": ShellState.askPower("logout"); break
        case "reboot": ShellState.askPower("reboot"); break
        case "poweroff": ShellState.askPower("poweroff"); break
        }
    }

    // En-tête : initiale, nom, ordinateur et version.
    Item {
        width: parent.width; height: 58
        Rectangle {
            id: avatar
            x: 10; anchors.verticalCenter: parent.verticalCenter
            width: 38; height: 38; radius: 19
            color: Theme.accent
            Text {
                anchors.centerIn: parent
                text: root.displayName.length ? root.displayName.charAt(0).toUpperCase() : "?"
                color: Theme.accentForeground; font.family: Theme.fontFamily; font.pixelSize: 16; font.weight: Font.DemiBold
            }
        }
        Column {
            anchors { left: avatar.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 1
            Label { width: parent.width; text: root.displayName; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Label { width: parent.width; text: Session.hostName() + " · VinX OS " + Qt.application.version; level: Label.Secondary; font.pixelSize: Theme.fsSm; elide: Text.ElideRight }
        }
    }
    Rectangle { x: 8; width: parent.width - 16; height: 1; color: Theme.border }

    component Row_: Rectangle {
        id: r
        property string icon
        property string label
        property string action
        property int badge: 0
        width: root.width; height: 34; radius: Theme.radiusSm
        color: ma.containsMouse ? Theme.surfaceHover : "transparent"
        Accessible.role: Accessible.MenuItem
        Accessible.name: label
        Icon { id: ic; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; name: r.icon; color: Theme.textSecondary }
        Label { anchors { left: ic.right; leftMargin: 10; verticalCenter: parent.verticalCenter } text: r.label }
        Rectangle {
            visible: r.badge > 0
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            height: 18; width: Math.max(18, badgeText.implicitWidth + 12); radius: 9
            color: Theme.accent
            Text { id: badgeText; anchors.centerIn: parent; text: r.badge; color: Theme.accentForeground; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: root.act(r.action) }
    }
    Item { width: 1; height: 2 }
    Row_ { icon: "info"; label: qsTr("À propos de cet ordinateur"); action: "about" }
    Row_ { icon: "update"; label: root.updateCount > 0 ? qsTr("Mises à jour disponibles") : qsTr("Mises à jour"); action: "updates"; badge: root.updateCount }
    Row_ { icon: "sliders"; label: qsTr("Paramètres…"); action: "settings" }
    Row_ { icon: "bag"; label: qsTr("Store…"); action: "store" }
    Row_ { icon: "close"; label: qsTr("Forcer à quitter…"); action: "force" }
    Item { width: 1; height: 2 }
    Rectangle { x: 8; width: parent.width - 16; height: 1; color: Theme.border }

    // Actions d'alimentation : ronds pastel, pictogramme de la couleur franche.
    component Round: Item {
        id: b
        property string icon
        property string label
        property string action
        property color tint     // couleur franche (pictogramme)
        width: (root.width - 8) / 5; height: 68
        Accessible.role: Accessible.Button
        Accessible.name: label
        Rectangle {
            id: disc
            anchors.horizontalCenter: parent.horizontalCenter; y: 6
            width: 40; height: 40; radius: 20
            color: Qt.rgba(b.tint.r, b.tint.g, b.tint.b, bm.containsMouse ? (Theme.dark ? 0.36 : 0.26) : (Theme.dark ? 0.24 : 0.16))
            border.width: Theme.highContrast ? 1 : 0
            border.color: Theme.border
            Behavior on color { ColorAnimation { duration: 120 } }
            Icon { anchors.centerIn: parent; width: 18; height: 18; name: b.icon; color: b.tint }
        }
        Text {
            anchors { top: disc.bottom; topMargin: 4; horizontalCenter: parent.horizontalCenter }
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: b.label; color: Theme.textSecondary; font.family: Theme.fontFamily; font.pixelSize: 11
        }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: root.act(b.action) }
    }
    Row {
        x: 4
        Round { icon: "lock"; label: qsTr("Verrouiller"); action: "lock"; tint: Theme.dark ? "#6FA4F0" : "#2F6FD0" }
        Round { icon: "moon"; label: qsTr("Veille"); action: "suspend"; tint: Theme.dark ? "#4FC3D6" : "#0B7285" }
        Round { icon: "logout"; label: qsTr("Déconnexion"); action: "logout"; tint: Theme.dark ? "#F0C04A" : "#B07A05" }
        Round { icon: "restart"; label: qsTr("Redémarrer"); action: "reboot"; tint: Theme.dark ? "#10DD8C" : "#0A8F5A" }
        Round { icon: "power"; label: qsTr("Éteindre"); action: "poweroff"; tint: Theme.dark ? "#FF7A70" : "#D9342B" }
    }
}
