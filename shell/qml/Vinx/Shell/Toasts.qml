import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Bulles de notification (3 au maximum), en haut à droite, sous la barre.
// Disparition après 6 s ; un clic ferme la bulle (la notification reste dans l'historique).
// Bulles vivantes (ADR 0061) : arrivée par la droite avec rebond, pile (les plus anciennes reculent
// derrière la dernière), dépliée au survol, fermeture en poussant la bulle vers la droite.
Item {
    id: toasts
    readonly property int spacing: Theme.space2
    width: 360
    property bool expanded: stackHover.hovered
    property real frontHeight: 60
    HoverHandler { id: stackHover }
    // Hauteur : bulle du dessus + bords des suivantes (pile), ou toutes (dépliée).
    height: {
        let h = 0
        for (let i = 0; i < stack.count; i++) {
            const it = stack.itemAt(i)
            if (!it) continue
            if (i === 0) h = it.height
            else if (expanded) h += toasts.spacing + it.height
            else h = Math.max(h, it.height + 8 * Math.min(i, 2))
        }
        return h + (hotplug.visible ? hotplug.height + toasts.spacing : 0)
    }
    function offsetOf(i) {
        let y = 0
        for (let k = 0; k < i; k++) { const it = stack.itemAt(k); if (it) y += it.height + toasts.spacing }
        return y
    }
    // Pas de bulles par-dessus un panneau ouvert (elles restent dans l'historique).
    visible: ShellState.openPanel === ""

    ListModel { id: live }

    // Branchement d'un écran : choix Étendre / Dupliquer / Seulement lui.
    DisplayHotplug { id: hotplug }
    // Aperçu (--open hotplug) : bulle d'un projecteur branché.
    function demoHotplug() { hotplug.mainOutput = "eDP-1"; hotplug.newOutput = "HDMI-A-1" }

    // Vérification automatique des mises à jour (session VinX réelle uniquement) :
    // 3 min après l'ouverture de session, puis toutes les 6 h.
    Timer {
        id: updateTimer
        readonly property int rev: Preferences.revision
        running: Session.environment("VINX_SESSION") === "1"
                 && (rev >= 0 && String(Preferences.value("updates/autoCheck", true)) !== "false")
        interval: 3 * 60 * 1000
        repeat: true
        onTriggered: { interval = 6 * 3600 * 1000; Updates.check() }
    }
    // Mises à jour de sécurité installées seules (ADR 0059) : une bulle discrète, une fois par installation.
    Timer {
        running: Session.environment("VINX_SESSION") === "1"
        interval: 2 * 60 * 1000
        repeat: true
        onTriggered: { interval = 3600 * 1000; toasts.checkSecurity() }
    }
    function checkSecurity() {
        const s = Updates.autoSecurity()
        if (!s.last || !s.last.date) return
        if (String(Preferences.value("updates/securitySeen", "")) === s.last.date) return
        Preferences.setValue("updates/securitySeen", s.last.date)
        Notifications.notifyFull(qsTr("Mises à jour"), qsTr("Système protégé"),
                                 qsTr("%n mise(s) à jour de sécurité installée(s) automatiquement.", "", s.last.packages.length)
                                 + (s.rebootRequired ? " " + qsTr("Redémarrez quand cela vous arrange pour les appliquer.") : ""),
                                 ["vinx-updates", qsTr("Détails")], { "desktop-entry": "org.vinx.updates" })
    }
    // Disque presque plein (moins de 10 % libre, ADR 0067) : une bulle par jour au plus.
    Timer {
        running: Session.environment("VINX_SESSION") === "1"
        interval: 5 * 60 * 1000
        repeat: true
        onTriggered: {
            interval = 30 * 60 * 1000
            const d = Storage.disk
            if (!d.total || d.free / d.total >= 0.1) return
            const today = new Date().toISOString().slice(0, 10)
            if (String(Preferences.value("storage/lowWarned", "")) === today) return
            Preferences.setValue("storage/lowWarned", today)
            Notifications.notifyFull(qsTr("Stockage"), qsTr("Espace disque presque plein"),
                                     qsTr("Il reste %1 de libre. Faites de la place en quelques clics.").arg(Storage.formatSize(d.free)),
                                     ["vinx-storage", qsTr("Faire de la place")], { "desktop-entry": "org.vinx.settings" })
        }
    }
    // Rappel 10 minutes avant un rendez-vous (agenda, ADR 0060), une seule fois par rendez-vous.
    property var reminded: ({})
    Timer {
        interval: 60 * 1000; running: true; repeat: true
        onTriggered: {
            const now = new Date()
            for (const e of Agenda.upcoming(1, 20)) {
                if (e.allDay) continue
                const mins = (e.start - now) / 60000
                const key = e.uid + e.start.getTime()
                if (mins > 0 && mins <= 10 && !toasts.reminded[key]) {
                    toasts.reminded[key] = true
                    Notifications.notify(qsTr("Agenda"), e.title,
                                         qsTr("À %1").arg(Qt.formatTime(e.start, "HH:mm")) + (e.location ? " · " + e.location : ""))
                }
            }
        }
    }
    property int notifiedCount: 0
    Connections {
        target: Updates
        function onFinished(ok) {
            if (Updates.applying || Updates.checking || Updates.count === 0) return
            // Option : les applications (Flathub) se mettent à jour seules, sans mot de passe.
            if (Updates.apps.length > 0 && String(Preferences.value("updates/autoApps", false)) === "true") {
                Updates.applyAll(true)
                if (Updates.system.length === 0) return
            }
            if (Updates.count === toasts.notifiedCount) return
            toasts.notifiedCount = Updates.count
            Notifications.notifyFull(qsTr("Mises à jour"), qsTr("Mises à jour disponibles"),
                                     qsTr("%n mise(s) à jour prête(s) à être installée(s).", "", Updates.count),
                                     ["vinx-updates", qsTr("Afficher")], { "desktop-entry": "org.vinx.store" })
        }
    }
    Connections {
        target: Notifications
        function onActionInvoked(id, key) {
            if (key === "vinx-updates") Session.launch("vinx-updates")
            else if (key === "vinx-storage") Session.launch("vinx-settings", ["--page", "storage"])
        }
    }
    Connections {
        target: Notifications
        function onPopup(id) {
            const n = Notifications.get(id)
            const entry = { nid: id, appName: n.appName || "", summary: n.summary, body: n.body, appIcon: n.appIcon || "",
                            critical: n.urgency === 2, actionsJson: JSON.stringify(n.actions || []) }
            for (let i = 0; i < live.count; i++)
                if (live.get(i).nid === id) { live.set(i, entry); return }
            live.insert(0, entry)
            if (live.count > 5) live.remove(5)
            ShellState.playSound("notification")
        }
        function onClosed(id) { toasts.remove(id) }
        // Notification sans action par défaut : on ouvre l'application qui l'a envoyée.
        function onLaunchRequested(desktopEntry) { Applications.launch(desktopEntry) }
    }
    // Fermeture animée : la bulle glisse vers la droite, puis quitte la liste.
    function remove(id) {
        for (let i = 0; i < live.count; i++)
            if (live.get(i).nid === id) {
                const it = stack.itemAt(i)
                if (it && !Theme.reduceMotion) it.leave()
                else live.remove(i)
                return
            }
    }
    function drop(id) {
        for (let i = 0; i < live.count; i++)
            if (live.get(i).nid === id) { live.remove(i); return }
    }

    Repeater {
        id: stack
        model: live
        delegate: Surface {
            id: toast
            required property int index
            required property int nid
            required property string appName
            required property string summary
            required property string body
            required property string appIcon
            required property bool critical
            required property string actionsJson
            readonly property var actions: JSON.parse(actionsJson)
            kind: Surface.Strong
            elevation: 2
            width: toasts.width
            readonly property real naturalHeight: content.implicitHeight + Theme.space3 * 2 + (toast.actions.length > 0 ? actionRow.height + Theme.space2 : 0)
            // Empilée : même hauteur que la bulle de devant, contenu caché (seul le bord dépasse).
            readonly property bool front: expanded || depth === 0
            height: front ? naturalHeight : toasts.frontHeight
            readonly property bool isTop: depth === 0
            onIsTopChanged: if (isTop) toasts.frontHeight = Qt.binding(() => toast.naturalHeight)
            borderColor: critical ? Theme.danger : Theme.borderStrong

            // Place dans la pile : la plus récente devant ; les autres reculent (dépliées au survol).
            readonly property int depth: index
            z: -depth
            visible: expanded || depth < 3
            property bool expanded: toasts.expanded
            // Sous la bulle de branchement d'écran quand elle est affichée.
            y: (hotplug.visible ? hotplug.height + toasts.spacing : 0) + (expanded ? toasts.offsetOf(depth) : 8 * Math.min(depth, 2))
            scale: expanded || depth === 0 ? 1 : 1 - 0.04 * Math.min(depth, 2)
            transformOrigin: Item.Bottom
            Behavior on y { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
            property real fade: expanded || depth === 0 ? 1 : depth === 1 ? 0.9 : 0.7
            // Arrivée : glissement depuis la droite avec un léger rebond.
            x: toasts.width + 24
            opacity: 0
            property bool leaving: false
            Component.onCompleted: { if (isTop) toasts.frontHeight = Qt.binding(() => toast.naturalHeight); x = 0; opacity = Qt.binding(() => toast.leaving ? 0 : toast.fade) }
            Behavior on x { enabled: !toast.swiping; NumberAnimation { duration: Theme.reduceMotion ? 0 : 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
            Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
            function leave() { leaving = true; x = toasts.width + 40; leaveTimer.start() }
            Timer { id: leaveTimer; interval: 260; onTriggered: toasts.drop(toast.nid) }
            property bool swiping: false

            // Les notifications critiques restent affichées jusqu'à ce qu'on les ferme.
            Timer { interval: 6000; running: !toast.critical && !hover.containsMouse && !toasts.expanded && !toast.leaving; onTriggered: toasts.remove(toast.nid) }

            Row {
                id: content
                opacity: toast.front ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
                x: Theme.space3; y: Theme.space3
                width: parent.width - Theme.space3 * 2
                spacing: Theme.space3
                Rectangle {
                    width: 32; height: 32; radius: 8
                    color: Theme.surfaceActive
                    // Icône de l'application ; à défaut, pictogramme VinX.
                    Icon { anchors.centerIn: parent; name: "bell"; color: Theme.textSecondary; visible: appImg.status !== Image.Ready }
                    Image {
                        id: appImg
                        anchors.centerIn: parent
                        width: 24; height: 24
                        sourceSize: Qt.size(48, 48)
                        source: toast.appIcon && toast.appIcon[0] === "/" ? "file://" + toast.appIcon
                              : "image://theme/" + (toast.appIcon || "preferences-desktop-notification")
                    }
                }
                Column {
                    width: parent.width - 44
                    spacing: 2
                    Label { text: toast.appName; level: Label.Tertiary; font.pixelSize: Theme.fsXs; width: parent.width }
                    Label { text: toast.summary; font.weight: Font.DemiBold; width: parent.width }
                    Label {
                        visible: toast.body !== ""
                        text: toast.body
                        level: Label.Secondary
                        font.pixelSize: Theme.fsSm
                        width: parent.width
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }
            }
            // Clic : action par défaut de l'application (ou ouverture de l'application).
            // Glisser vers la droite ferme la bulle (souris ou doigt) ; un simple clic l'ouvre.
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                property real pressX: 0
                property bool moved: false
                onPressed: (m) => { pressX = mapToItem(toasts, m.x, 0).x; moved = false }
                onPositionChanged: (m) => {
                    if (!pressed) return
                    const dx = mapToItem(toasts, m.x, 0).x - pressX
                    if (Math.abs(dx) > 6) { moved = true; toast.swiping = true }
                    if (toast.swiping) toast.x = Math.max(0, dx)
                }
                onReleased: {
                    if (!toast.swiping) return
                    toast.swiping = false
                    if (toast.x > toast.width * 0.3) toast.leave(); else toast.x = 0
                }
                onClicked: if (!moved) { toasts.remove(toast.nid); Notifications.activate(toast.nid) }
            }
            IconButton {
                anchors { right: parent.right; top: parent.top; margins: 6 }
                width: 22; height: 22
                flat: true
                iconName: "close"
                toolTip: qsTr("Fermer")
                visible: (hover.containsMouse || toast.critical) && toast.front
                onClicked: toasts.remove(toast.nid)
            }
            // Boutons d'action (« Répondre », « Ouvrir »…).
            Row {
                id: actionRow
                visible: toast.actions.length > 0 && toast.front
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                spacing: Theme.space2
                Repeater {
                    model: toast.actions
                    Button {
                        required property var modelData
                        text: modelData.label
                        onClicked: { toasts.remove(toast.nid); Notifications.invokeAction(toast.nid, modelData.key) }
                    }
                }
            }
        }
    }
}
