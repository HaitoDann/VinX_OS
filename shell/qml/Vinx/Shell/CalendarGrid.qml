import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System

// Grille d'un mois (lundi en premier), partagée par le panneau calendrier et le widget.
Column {
    id: cal
    property int offset: 0
    property bool compact: false
    // Jour choisi (agenda, ADR 0060) ; null : aucun. Les jours avec rendez-vous ont un point.
    property var selected: null
    signal picked(date day)
    readonly property var marked: { Agenda.revision; return Agenda.markedDays(shown.getFullYear(), shown.getMonth() + 1) }
    readonly property date today: new Date()
    readonly property date shown: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    spacing: compact ? Theme.space2 : Theme.space3

    Item {
        width: parent.width; height: 28
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: { const s = cal.shown.toLocaleDateString(Qt.locale(), "MMMM yyyy"); return s.charAt(0).toUpperCase() + s.slice(1) }
            font.weight: Font.DemiBold
            font.pixelSize: cal.compact ? Theme.fsMd : Theme.fsLg
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            IconButton { iconName: "chevron-l"; flat: true; toolTip: qsTr("Mois précédent"); onClicked: cal.offset-- }
            Button { text: qsTr("Aujourd'hui"); variant: Button.Ghost; visible: cal.offset !== 0 && !cal.compact; onClicked: cal.offset = 0 }
            IconButton { iconName: "chevron-r"; flat: true; toolTip: qsTr("Mois suivant"); onClicked: cal.offset++ }
        }
    }

    Grid {
        id: grid
        columns: 7
        readonly property real cell: cal.width / 7
        readonly property int firstDay: (cal.shown.getDay() + 6) % 7
        readonly property int daysInMonth: new Date(cal.shown.getFullYear(), cal.shown.getMonth() + 1, 0).getDate()
        readonly property int daysPrev: new Date(cal.shown.getFullYear(), cal.shown.getMonth(), 0).getDate()

        Repeater {
            // Initiales des jours (lundi → dimanche) dans la langue de l'interface.
            model: [1, 2, 3, 4, 5, 6, 0].map(d => Qt.locale().dayName(d, Locale.NarrowFormat).toUpperCase())
            Label {
                width: grid.cell; height: 24
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                level: Label.Tertiary
                font.pixelSize: Theme.fsXs
                font.weight: Font.DemiBold
            }
        }
        Repeater {
            model: 42
            Item {
                readonly property int n: index - grid.firstDay + 1
                readonly property bool inMonth: n >= 1 && n <= grid.daysInMonth
                readonly property bool isToday: inMonth && cal.offset === 0 && n === cal.today.getDate()
                readonly property bool isSelected: inMonth && cal.selected !== null && cal.selected.getFullYear() === cal.shown.getFullYear()
                                                   && cal.selected.getMonth() === cal.shown.getMonth() && cal.selected.getDate() === n
                width: grid.cell; height: cal.compact ? 28 : 32
                Rectangle {
                    anchors.centerIn: parent
                    width: cal.compact ? 24 : 28; height: width; radius: width / 2
                    color: parent.isToday ? Theme.accent : dayMouse.containsMouse && parent.inMonth ? Theme.surfaceHover : "transparent"
                    border.width: parent.isSelected && !parent.isToday ? 1.5 : 0
                    border.color: Theme.accent
                }
                Rectangle {
                    visible: parent.inMonth && cal.marked.indexOf(parent.n) >= 0
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: cal.compact ? 0 : 1 }
                    width: 4; height: 4; radius: 2
                    color: parent.isToday ? Theme.accentText : Theme.accent
                }
                MouseArea {
                    id: dayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: parent.inMonth
                    onClicked: cal.picked(new Date(cal.shown.getFullYear(), cal.shown.getMonth(), parent.n))
                }
                Label {
                    anchors.centerIn: parent
                    text: parent.n < 1 ? grid.daysPrev + parent.n : parent.n > grid.daysInMonth ? parent.n - grid.daysInMonth : parent.n
                    color: parent.isToday ? Theme.accentText : parent.inMonth ? Theme.text : Theme.textTertiary
                    font.pixelSize: Theme.fsSm
                    font.weight: parent.isToday ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
}
