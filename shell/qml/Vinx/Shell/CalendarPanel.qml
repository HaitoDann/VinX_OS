import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Calendrier du mois (navigation par mois) et zone de notifications (étape 6).
Column {
    id: cal
    spacing: Theme.space3
    width: 300

    function reset() { grid.offset = 0; search.text = ""; day = new Date(); adding = false }

    // Agenda (ADR 0060) : rendez-vous du jour choisi (aujourd'hui par défaut).
    property date day: new Date()
    property bool adding: false
    readonly property var events: { Agenda.revision; return Agenda.eventsOn(day) }
    function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }

    CalendarGrid { id: grid; width: parent.width; selected: cal.day; onPicked: (d) => { cal.day = d; cal.adding = false } }

    Item {
        width: parent.width; height: 22
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: { const t = new Date(); return cal.sameDay(cal.day, t) ? qsTr("Aujourd'hui")
                    : cal.sameDay(cal.day, new Date(t.getFullYear(), t.getMonth(), t.getDate() + 1)) ? qsTr("Demain")
                    : cal.day.toLocaleDateString(Qt.locale(), "dddd d MMMM") }
            level: Label.Secondary; font.pixelSize: Theme.fsSm; font.weight: Font.DemiBold
        }
        Button {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: cal.adding ? qsTr("Annuler") : qsTr("+ Ajouter"); variant: Button.Ghost
            onClicked: { cal.adding = !cal.adding; if (cal.adding) titleInput.forceActiveFocus() }
        }
    }
    // Ajout rapide : titre, heure de début et de fin (vides : toute la journée).
    Column {
        visible: cal.adding
        width: parent.width
        spacing: Theme.space2
        component Field: Rectangle {
            property alias input: inp
            property string placeholder
            height: 30; radius: Theme.radiusMd
            color: Theme.surfaceHover
            border.width: inp.activeFocus ? 2 : 0
            border.color: Theme.accent
            TextInput {
                id: inp
                anchors { left: parent.left; right: parent.right; margins: Theme.space2; verticalCenter: parent.verticalCenter }
                font.family: Theme.fontFamily; font.pixelSize: Theme.fsSm
                color: Theme.text; selectByMouse: true; clip: true
                onAccepted: cal.saveEvent()
            }
            Label { visible: inp.text === ""; text: parent.placeholder; level: Label.Tertiary; font.pixelSize: Theme.fsSm; anchors { left: inp.left; verticalCenter: parent.verticalCenter } }
        }
        Field { id: titleField; width: parent.width; placeholder: qsTr("Titre du rendez-vous") }
        Row {
            spacing: Theme.space2
            Field { id: startField; width: 70; placeholder: qsTr("14:00") }
            Field { id: endField; width: 70; placeholder: qsTr("15:00") }
            Button { text: qsTr("Enregistrer"); variant: Button.Primary; onClicked: cal.saveEvent() }
        }
        Label { text: qsTr("Sans heure : toute la journée."); level: Label.Tertiary; font.pixelSize: Theme.fsXs }
    }
    property alias titleInput: titleField.input
    function saveEvent() {
        if (Agenda.addEvent(titleField.input.text, day, startField.input.text, endField.input.text)) {
            titleField.input.text = ""; startField.input.text = ""; endField.input.text = ""; adding = false
        }
    }
    Label {
        visible: cal.events.length === 0 && !cal.adding
        text: qsTr("Aucun rendez-vous")
        level: Label.Tertiary; font.pixelSize: Theme.fsSm
    }
    Repeater {
        model: cal.events
        Rectangle {
            id: ev
            required property var modelData
            width: cal.width
            height: evCol.implicitHeight + Theme.space2 * 2
            radius: Theme.radiusMd
            color: Theme.surfaceHover
            Rectangle { width: 3; height: parent.height - 8; anchors { left: parent.left; leftMargin: 3; verticalCenter: parent.verticalCenter } radius: 2; color: ev.modelData.color || Theme.accent }
            Column {
                id: evCol
                x: Theme.space3; y: Theme.space2
                width: parent.width - Theme.space3 * 2 - (ev.modelData.local ? 24 : 0)
                spacing: 1
                Label { text: ev.modelData.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSm; width: parent.width; elide: Text.ElideRight }
                Label {
                    width: parent.width; elide: Text.ElideRight
                    text: (ev.modelData.allDay ? qsTr("Toute la journée")
                           : Qt.formatTime(ev.modelData.start, "HH:mm") + " – " + Qt.formatTime(ev.modelData.end, "HH:mm"))
                          + (ev.modelData.location ? " · " + ev.modelData.location : "")
                          + (ev.modelData.local ? "" : " · " + ev.modelData.source)
                    level: Label.Secondary; font.pixelSize: Theme.fsXs
                }
            }
            IconButton {
                visible: ev.modelData.local
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                width: 22; height: 22; flat: true; iconName: "close"
                toolTip: qsTr("Supprimer ce rendez-vous")
                onClicked: Agenda.removeEvent(ev.modelData.uid)
            }
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.border }

    // ---------- Notifications ----------
    Item {
        width: parent.width; height: 24
        Label { text: qsTr("Notifications"); level: Label.Secondary; font.pixelSize: Theme.fsSm; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
        Button {
            visible: Notifications.count > 0
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: qsTr("Tout effacer"); variant: Button.Ghost
            onClicked: Notifications.clear()
        }
    }
    Label {
        visible: Notifications.count === 0
        text: Notifications.doNotDisturb ? qsTr("Aucune notification · Ne pas déranger activé") : qsTr("Aucune notification")
        level: Label.Tertiary; font.pixelSize: Theme.fsSm
        width: parent.width; horizontalAlignment: Text.AlignHCenter; height: 28
    }
    // Recherche dans l'historique (gardé 7 jours, ADR 0060).
    Rectangle {
        visible: Notifications.count > 3
        width: parent.width; height: 30; radius: Theme.radiusMd
        color: Theme.surfaceHover
        border.width: search.activeFocus ? 2 : 0
        border.color: Theme.accent
        Icon { id: searchIcon; name: "search"; width: 13; height: 13; color: Theme.textTertiary; anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter } }
        TextInput {
            id: search
            anchors { left: searchIcon.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontFamily; font.pixelSize: Theme.fsSm
            color: Theme.text; selectByMouse: true; clip: true
            Accessible.name: qsTr("Rechercher dans les notifications")
        }
        Label { visible: search.text === ""; text: qsTr("Rechercher dans l'historique"); level: Label.Tertiary; font.pixelSize: Theme.fsSm; anchors { left: search.left; verticalCenter: parent.verticalCenter } }
    }
    // Historique par jour, puis par application (du plus récent au plus ancien).
    Flickable {
        visible: Notifications.count > 0
        width: parent.width
        height: Math.min(groupsColumn.height, Math.max(150, 340 - cal.events.length * 52 - (cal.adding ? 120 : 0)))
        contentHeight: groupsColumn.height
        clip: true
        Column {
            id: groupsColumn
            width: parent.width
            spacing: Theme.space3
            Repeater {
                id: groupsRepeater
                model: { Notifications.revision; return Notifications.groups(search.text) }
                Column {
                    id: group
                    required property var modelData
                    required property int index
                    // Titre du jour au premier groupe de chaque jour.
                    Label {
                        visible: group.index === 0 || groupsRepeater.model[group.index - 1].day !== group.modelData.day
                        text: group.modelData.day
                        level: Label.Tertiary; font.pixelSize: Theme.fsXs; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase
                        topPadding: group.index === 0 ? 0 : Theme.space2
                    }
                    width: groupsColumn.width
                    spacing: Theme.space1
                    Item {
                        width: parent.width; height: 22
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: group.modelData.count > 1 ? qsTr("%1 · %2").arg(group.modelData.appName).arg(group.modelData.count) : group.modelData.appName
                            level: Label.Secondary
                            font.pixelSize: Theme.fsSm
                            font.weight: Font.DemiBold
                        }
                        IconButton {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 22; height: 22; flat: true
                            iconName: "close"
                            toolTip: qsTr("Effacer les notifications de %1").arg(group.modelData.appName)
                            onClicked: Notifications.dismissApp(group.modelData.appName)
                        }
                    }
                    Repeater {
                        model: group.modelData.items
                        Rectangle {
                            id: card
                            required property var modelData
                            width: group.width
                            height: col.implicitHeight + Theme.space2 * 2
                            radius: Theme.radiusMd
                            color: cardMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                            border.width: modelData.urgency === 2 ? 1 : 0
                            border.color: Theme.danger
                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: { ShellState.close(); Notifications.activate(card.modelData.id) }
                            }
                            Column {
                                id: col
                                x: Theme.space3; y: Theme.space2
                                width: parent.width - Theme.space3 * 2 - 24
                                spacing: 2
                                Label { text: Qt.formatTime(card.modelData.time, "HH:mm"); level: Label.Tertiary; font.pixelSize: Theme.fsXs; width: parent.width }
                                Label { text: card.modelData.summary; font.weight: Font.DemiBold; width: parent.width }
                                Label { visible: card.modelData.body !== ""; text: card.modelData.body; level: Label.Secondary; font.pixelSize: Theme.fsSm; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                                Row {
                                    visible: card.modelData.actions.length > 0
                                    spacing: Theme.space2
                                    topPadding: Theme.space1
                                    Repeater {
                                        model: card.modelData.actions
                                        Button {
                                            required property var modelData
                                            text: modelData.label
                                            onClicked: { ShellState.close(); Notifications.invokeAction(card.modelData.id, modelData.key) }
                                        }
                                    }
                                }
                            }
                            IconButton {
                                anchors { right: parent.right; top: parent.top; margins: 4 }
                                width: 22; height: 22
                                flat: true
                                iconName: "close"
                                toolTip: qsTr("Effacer")
                                onClicked: Notifications.dismiss(card.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
