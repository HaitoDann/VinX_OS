import QtQuick
import Vinx.Theme

// En-tête intégré des fenêtres VinX (ADR 0064) : la fenêtre est sans décoration KWin
// (flags: Qt.Window | Qt.FramelessWindowHint) et ce composant, posé en remplissage au-dessus du
// contenu, fournit :
// - les pastilles réduire / agrandir / fermer en haut à droite (mêmes couleurs que les fenêtres VinX) ;
// - la zone de déplacement (bande du haut, sous le contenu : les boutons de la barre d'outils restent
//   cliquables ; double-clic : agrandir) ;
// - les bords de redimensionnement ;
// - un contour fin (pas d'ombre de décoration sur une fenêtre sans bordure, sauf ombre fournie par vinx).
// L'application laisse « controlsWidth » libre à droite de sa barre d'outils.
Item {
    id: chrome
    anchors.fill: parent
    z: 1000
    property int titleHeight: 48
    property Item dragTarget: null            // facultatif : zone de déplacement fournie par l'application
    readonly property var win: Window.window
    readonly property bool maximized: !!win && (win.visibility === Window.Maximized || win.visibility === Window.FullScreen)
    readonly property bool active: !!win && win.active
    readonly property int controlsWidth: controls.width + Theme.space3 * 2

    function toggleMaximize() { if (!win) return; maximized ? win.showNormal() : win.showMaximized() }

    // Coins arrondis sans masque (ADR 0069, remplace l'OpacityMask de l'ADR 0065 qui donnait un cadre
    // noir sur le ThinkPad X13) : la fenêtre devient transparente, son fond est un rectangle arrondi
    // dessiné ici, et chaque zone de l'application qui touche un coin (barre latérale, barre d'état…)
    // porte elle-même le rayon « radius » ci-dessous. Aucun calque, aucun effet graphique.
    // Seules les applications qui ont adapté leurs bords l'activent (roundContent: true) ;
    // l'application lit la préférence windows/roundedCorners ; option --square-corners : coins carrés ;
    // --corners les force en rendu hors écran (captures de vérification).
    property color windowColor: Theme.surfaceWindow
    readonly property int cornerRadius: 12
    property bool roundContent: false
    readonly property bool cornersAllowed: (Qt.platform.pluginName !== "offscreen" || Qt.application.arguments.indexOf("--corners") >= 0)
        && Qt.application.arguments.indexOf("--square-corners") < 0
    readonly property bool rounded: roundContent && cornersAllowed && chrome.visible && !maximized
    // Rayon à appliquer aux zones de l'application qui touchent un coin (0 si coins carrés).
    readonly property int radius: rounded ? cornerRadius : 0
    property color _savedColor
    onRoundedChanged: applyCorners()
    function applyCorners() {
        if (!win) return
        if (rounded) { if (win.color.a > 0) _savedColor = win.color; win.color = "transparent" }
        else if (win.color.a === 0) win.color = _savedColor.a > 0 ? _savedColor : windowColor
    }
    Component.onCompleted: Qt.callLater(applyCorners)
    Rectangle {
        id: background
        parent: chrome.parent
        z: -2
        anchors.fill: parent
        visible: chrome.rounded
        radius: chrome.cornerRadius
        color: chrome.windowColor
    }

    // Déplacement : bande du haut, placée sous le contenu (z négatif par rapport à la fenêtre).
    MouseArea {
        id: drag
        parent: chrome.parent
        z: -1
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: chrome.titleHeight
        acceptedButtons: Qt.LeftButton
        onPressed: if (chrome.win) chrome.win.startSystemMove()
        onDoubleClicked: chrome.toggleMaximize()
    }

    // Contour fin (sauf fenêtre agrandie), arrondi comme la fenêtre.
    Rectangle {
        anchors.fill: parent
        radius: chrome.rounded ? chrome.cornerRadius : 0
        visible: !chrome.maximized
        color: "transparent"
        border.width: 1
        // Filet d'un pixel (point 2 du nouveau look) : détache la fenêtre d'un fond clair.
        border.color: Theme.dark ? "#FFFFFF24" : (chrome.active ? "#06130D24" : "#06130D1A")
    }

    // Pastilles : réduire, agrandir, fermer (comme la décoration VinX, ADR 0024).
    Row {
        id: controls
        anchors { right: parent.right; rightMargin: Theme.space4; top: parent.top; topMargin: (chrome.titleHeight - height) / 2 }
        spacing: 8
        property bool hovered: hoverZone.hovered
        HoverHandler { id: hoverZone }
        Repeater {
            model: [
                { kind: "min", color: "#FEBC2E", tip: qsTr("Réduire") },
                { kind: "max", color: "#28C840", tip: qsTr("Agrandir") },
                { kind: "close", color: "#FF5F57", tip: qsTr("Fermer") }
            ]
            Rectangle {
                required property var modelData
                width: 14; height: 14; radius: 7
                color: chrome.active || controls.hovered ? modelData.color : (Theme.dark ? "#3A3E3C" : "#D2D0C9")
                Accessible.role: Accessible.Button
                Accessible.name: modelData.tip
                // Pictogramme au survol.
                Canvas {
                    anchors.fill: parent
                    visible: controls.hovered
                    property string kind: modelData.kind
                    onVisibleChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        c.strokeStyle = "#4D1F0C"; c.lineWidth = 1.4; c.lineCap = "round"
                        c.beginPath()
                        if (kind === "min") { c.moveTo(4, 7); c.lineTo(10, 7) }
                        else if (kind === "close") { c.moveTo(4.5, 4.5); c.lineTo(9.5, 9.5); c.moveTo(9.5, 4.5); c.lineTo(4.5, 9.5) }
                        else { c.moveTo(4.5, 9.5); c.lineTo(9.5, 4.5); c.moveTo(6, 4.5); c.lineTo(9.5, 4.5); c.lineTo(9.5, 8) }
                        c.stroke()
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (!chrome.win) return
                        if (modelData.kind === "min") chrome.win.showMinimized()
                        else if (modelData.kind === "max") chrome.toggleMaximize()
                        else chrome.win.close()
                    }
                }
            }
        }
    }

    // Bords de redimensionnement (6 px ; coins de 14 px).
    component Edge: MouseArea {
        property int edges
        enabled: !chrome.maximized
        hoverEnabled: true
        onPressed: if (chrome.win) chrome.win.startSystemResize(edges)
    }
    Edge { edges: Qt.LeftEdge; anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 14; bottomMargin: 14 } width: 6; cursorShape: Qt.SizeHorCursor }
    Edge { edges: Qt.RightEdge; anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 14; bottomMargin: 14 } width: 6; cursorShape: Qt.SizeHorCursor }
    Edge { edges: Qt.TopEdge; anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 } height: 5; cursorShape: Qt.SizeVerCursor }
    Edge { edges: Qt.BottomEdge; anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 } height: 6; cursorShape: Qt.SizeVerCursor }
    Edge { edges: Qt.TopEdge | Qt.LeftEdge; anchors { top: parent.top; left: parent.left } width: 14; height: 14; cursorShape: Qt.SizeFDiagCursor }
    Edge { edges: Qt.TopEdge | Qt.RightEdge; anchors { top: parent.top; right: parent.right } width: 14; height: 14; cursorShape: Qt.SizeBDiagCursor }
    Edge { edges: Qt.BottomEdge | Qt.LeftEdge; anchors { bottom: parent.bottom; left: parent.left } width: 14; height: 14; cursorShape: Qt.SizeBDiagCursor }
    Edge { edges: Qt.BottomEdge | Qt.RightEdge; anchors { bottom: parent.bottom; right: parent.right } width: 14; height: 14; cursorShape: Qt.SizeFDiagCursor }
}
