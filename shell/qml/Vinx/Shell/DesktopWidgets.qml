import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell
import "StudioComponents.js" as Kit

// Widgets optionnels du bureau : Horloge, Calendrier, Note rapide (désactivés sauf l'horloge),
// et widgets personnels dessinés avec VinX Studio (ADR 0085).
Item {
    id: widgets
    readonly property int rev: Preferences.revision
    function isOn(k, def) { rev; const v = Preferences.value("widgets/" + k, def); return v === true || v === "true" }
    property date now: new Date()
    Timer { interval: 15000; running: true; repeat: true; onTriggered: widgets.now = new Date() }

    readonly property real firstY: Theme.topbarHeight + Theme.space5

    // Position par défaut : chaque widget visible se place sous le précédent.
    Widget {
        id: clockW
        key: "clock"
        visible: widgets.isOn("clock", true)
        defaultPosition: Qt.point(Theme.space5, widgets.firstY)
        Column {
            spacing: Theme.space1
            Label { text: Qt.formatTime(widgets.now, (Preferences.revision >= 0 && String(Preferences.value("clock/24h", true)) === "false") ? "h:mm AP" : "HH:mm"); font.pixelSize: Theme.fsDisplay; font.weight: Font.Light }
            Label {
                text: { const s = widgets.now.toLocaleDateString(Qt.locale(), "dddd d MMMM"); return s.charAt(0).toUpperCase() + s.slice(1) }
                level: Label.Secondary
            }
        }
    }

    Widget {
        id: calendarW
        key: "calendar"
        visible: widgets.isOn("calendar", false)
        defaultPosition: Qt.point(Theme.space5, clockW.visible ? clockW.y + clockW.height + Theme.space4 : widgets.firstY)
        CalendarGrid { width: parent.width; compact: true }
    }

    // Prochains rendez-vous (agenda, ADR 0060).
    Widget {
        id: agendaW
        key: "agenda"
        visible: widgets.isOn("agenda", false)
        defaultPosition: Qt.point(Theme.space5, calendarW.visible ? calendarW.y + calendarW.height + Theme.space4
                                              : clockW.visible ? clockW.y + clockW.height + Theme.space4 : widgets.firstY)
        readonly property var items: { Agenda.revision; widgets.now; return Agenda.upcoming(7, 4) }
        Column {
            width: parent.width
            spacing: Theme.space2
            Label { text: qsTr("Prochains rendez-vous"); level: Label.Tertiary; font.pixelSize: Theme.fsXs; font.weight: Font.DemiBold }
            Label { visible: agendaW.items.length === 0; text: qsTr("Rien de prévu cette semaine."); level: Label.Secondary; font.pixelSize: Theme.fsSm }
            Repeater {
                model: agendaW.items
                Column {
                    required property var modelData
                    width: parent.width
                    Label { text: modelData.title; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                    Label {
                        width: parent.width; elide: Text.ElideRight
                        level: Label.Secondary; font.pixelSize: Theme.fsSm
                        text: {
                            const s = modelData.start, t = new Date(widgets.now)
                            const d0 = new Date(t.getFullYear(), t.getMonth(), t.getDate())
                            const days = Math.round((new Date(s.getFullYear(), s.getMonth(), s.getDate()) - d0) / 86400000)
                            const dayText = days === 0 ? qsTr("Aujourd'hui") : days === 1 ? qsTr("Demain") : s.toLocaleDateString(Qt.locale(), "dddd")
                            if (modelData.allDay) return dayText + " · " + qsTr("toute la journée")
                            const mins = Math.round((s - widgets.now) / 60000)
                            return dayText + " · " + Qt.formatTime(s, "HH:mm") + (mins > 0 && mins < 60 ? " · " + qsTr("dans %1 min").arg(mins) : "")
                        }
                    }
                }
            }
        }
    }

    Widget {
        key: "note"
        visible: widgets.isOn("note", false)
        defaultPosition: Qt.point(Theme.space5, agendaW.visible ? agendaW.y + agendaW.height + Theme.space4
                                              : calendarW.visible ? calendarW.y + calendarW.height + Theme.space4
                                              : clockW.visible ? clockW.y + clockW.height + Theme.space4 : widgets.firstY)
        Column {
            width: parent.width
            spacing: Theme.space2
            Label { text: qsTr("Note rapide"); level: Label.Tertiary; font.pixelSize: Theme.fsXs; font.weight: Font.DemiBold }
            TextEdit {
                id: note
                width: parent.width
                height: Math.max(90, contentHeight)
                wrapMode: TextEdit.Wrap
                color: Theme.text
                selectionColor: Theme.accent
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fsMd
                text: Preferences.value("widgets/note/text", "")
                onTextChanged: saveTimer.restart()
                Timer { id: saveTimer; interval: 600; onTriggered: Preferences.setValue("widgets/note/text", note.text) }
                Label { visible: note.text === "" && !note.activeFocus; text: qsTr("Écrire une note…"); level: Label.Tertiary }
            }
        }
    }

    // ---------- Widgets personnels ----------
    // Recréés seulement si leur fichier change ; un widget refusé ou en erreur est ignoré, les autres restent.
    property var personal: ({})              // nom → { text, item }
    readonly property bool suspended: isOn("suspended", false)
    readonly property var wanted: suspended ? [] : UserWidgets.items.filter(w => isOn("perso/" + w.name, true))
    readonly property string wantedKey: JSON.stringify(wanted)   // les autres préférences ne rechargent rien
    onWantedKeyChanged: Qt.callLater(syncPersonal)          // différé : syncPersonal peut changer une préférence

    function syncPersonal() {
        const next = {}, fresh = []
        for (const w of wanted) {
            const old = personal[w.name]
            if (old && old.text === w.text) next[w.name] = old
            else fresh.push(w)
        }
        for (const name in personal) if (!next[name] && personal[name].item) { personal[name].item.visible = false; personal[name].item.destroy() }
        if (fresh.length && !UserWidgets.guard()) {
            // Le bureau s'est arrêté deux fois juste après les avoir chargés.
            personal = next
            Preferences.setValue("widgets/suspended", true)
            Notifications.notify("VinX OS", qsTr("Vos widgets sont en pause"),
                                 qsTr("Le bureau s'est arrêté deux fois en les affichant. Paramètres → Bureau permet de les retirer ou de les réactiver."))
            return
        }
        for (const w of fresh) {
            let item = null
            const no = Kit.refusal(w.text)
            if (no === "") {
                try { item = Qt.createQmlObject(Kit.desktop(w.text, "perso/" + w.name), widgets, "widget-" + w.name + ".qml") }
                catch (e) { console.warn("widget " + w.name + " : " + (e.qmlErrors && e.qmlErrors.length ? e.qmlErrors[0].message : e)) }
            } else console.warn("widget " + w.name + " : " + no)
            next[w.name] = { text: w.text, item: item }
        }
        personal = next
        // Position de départ : une deuxième colonne, l'un sous l'autre.
        let above = null
        for (const w of wanted) {
            const it = next[w.name].item, top = above
            if (!it) continue
            it.defaultPosition = Qt.binding(() => Qt.point(Theme.space5 * 2 + 260, top ? top.y + top.height + Theme.space4 : widgets.firstY))
            above = it
        }
    }
}
