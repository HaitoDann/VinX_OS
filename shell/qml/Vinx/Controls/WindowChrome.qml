import QtQuick
import Vinx.Theme
import Vinx.Controls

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
    // Boutons à gauche (ADR 0076) : posés dans la barre latérale flottante, ordre fermer / réduire / agrandir.
    property bool controlsLeft: false
    readonly property int controlsWidth: controlsLeft ? Theme.space3 : controls.width + Theme.space3 * 2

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
    // Fenêtre transparente dès que les coins arrondis sont possibles, même agrandie ou en plein écran :
    // le fond est alors toujours le rectangle « background » (carré quand la fenêtre est agrandie).
    // Avant la 0.63.1, la couleur de la fenêtre était rendue au passage en plein écran, ce qui échouait
    // parfois : fond noir et textes à peine lisibles (« mode sombre bizarre »).
    readonly property bool transparentWindow: roundContent && cornersAllowed
    property color _savedColor
    onTransparentWindowChanged: applyCorners()
    function applyCorners() {
        if (!win) return
        if (transparentWindow) { if (win.color.a > 0) _savedColor = win.color; win.color = "transparent" }
        else if (win.color.a === 0) win.color = _savedColor.a > 0 ? _savedColor : windowColor
    }
    Component.onCompleted: Qt.callLater(applyCorners)
    Rectangle {
        id: background
        parent: chrome.parent
        z: -2
        anchors.fill: parent
        visible: chrome.transparentWindow
        radius: chrome.rounded ? chrome.cornerRadius : 0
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
        x: chrome.controlsLeft ? 20 : parent.width - width - Theme.space4
        y: chrome.controlsLeft ? 20 : (chrome.titleHeight - height) / 2
        spacing: 8
        property bool hovered: hoverZone.hovered
        HoverHandler { id: hoverZone }
        Repeater {
            model: chrome.controlsLeft ? [
                { kind: "close", color: "#FF5F57", tip: qsTr("Fermer") },
                { kind: "min", color: "#FEBC2E", tip: qsTr("Réduire") },
                { kind: "max", color: "#28C840", tip: qsTr("Agrandir") }
            ] : [
                { kind: "min", color: "#FEBC2E", tip: qsTr("Réduire") },
                { kind: "max", color: "#28C840", tip: qsTr("Agrandir") },
                { kind: "close", color: "#FF5F57", tip: qsTr("Fermer") }
            ]
            Rectangle {
                required property var modelData
                width: chrome.controlsLeft ? 12 : 14; height: width; radius: width / 2
                color: chrome.active || controls.hovered ? modelData.color : (Theme.dark ? "#3A3E3C" : "#CDD4D1")
                Accessible.role: Accessible.Button
                Accessible.name: modelData.tip
                // Pictogramme au survol.
                Canvas {
                    anchors.fill: parent
                    visible: controls.hovered
                    property string kind: modelData.kind
                    onVisibleChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset(); c.scale(width / 14, height / 14)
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
                    hoverEnabled: true
                    // Pastille verte : survol prolongé = grille des dispositions (ADR 0072).
                    onContainsMouseChanged: if (modelData.kind === "max") { if (containsMouse) layoutDelay.restart(); else layoutDelay.stop() }
                    onPressAndHold: if (modelData.kind === "max") layoutPicker.visible = true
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

    // Dispositions (ADR 0072) : six schémas ; chaque zone d'un schéma place la fenêtre à cet endroit
    // (par le script KWin « vinxlayouts » ; sans KWin, rien ne se passe).
    Timer { id: layoutDelay; interval: 550; onTriggered: layoutPicker.visible = true }
    Rectangle {
        id: layoutPicker
        objectName: "layoutPicker"
        visible: false
        z: 1000
        width: layoutGrid.width + 20; height: layoutGrid.height + layoutTitle.height + 26
        x: chrome.controlsLeft ? controls.x - 6 : controls.x + controls.width + 6 - width
        y: controls.y + controls.height + 8
        radius: 12
        color: Theme.dark ? "#242A27" : "#FFFFFF"
        border.width: 1; border.color: Theme.border
        HoverHandler { id: pickerHover; onHoveredChanged: if (!hovered) pickerClose.restart(); else pickerClose.stop() }
        Timer { id: pickerClose; interval: 400; onTriggered: if (!pickerHover.hovered) layoutPicker.visible = false }
        onVisibleChanged: if (visible) pickerClose.restart()
        Label { id: layoutTitle; x: 10; y: 8; text: qsTr("Disposer la fenêtre"); font.pixelSize: Theme.fsXs; level: Label.Secondary }
        Grid {
            id: layoutGrid
            x: 10; y: layoutTitle.y + layoutTitle.height + 8
            columns: 3; spacing: 8
            Repeater {
                model: [
                    [{ id: "left-half", r: [0, 0, 1/2, 1] }, { id: "right-half", r: [1/2, 0, 1/2, 1] }],
                    [{ id: "left-two", r: [0, 0, 2/3, 1] }, { id: "right-one", r: [2/3, 0, 1/3, 1] }],
                    [{ id: "left-one", r: [0, 0, 1/3, 1] }, { id: "right-two", r: [1/3, 0, 2/3, 1] }],
                    [{ id: "left-one", r: [0, 0, 1/3, 1] }, { id: "center-one", r: [1/3, 0, 1/3, 1] }, { id: "right-one", r: [2/3, 0, 1/3, 1] }],
                    [{ id: "full", r: [0, 0, 1, 1] }],
                    [{ id: "top-left", r: [0, 0, 1/2, 1/2] }, { id: "top-right", r: [1/2, 0, 1/2, 1/2] },
                     { id: "bottom-left", r: [0, 1/2, 1/2, 1/2] }, { id: "bottom-right", r: [1/2, 1/2, 1/2, 1/2] }]
                ]
                Rectangle {
                    id: scheme
                    required property var modelData
                    width: 58; height: 38; radius: 6
                    color: Theme.dark ? "#1A1F1D" : "#EEF2F0"
                    Repeater {
                        model: scheme.modelData
                        Rectangle {
                            required property var modelData
                            x: 3 + (scheme.width - 6) * modelData.r[0] + 1
                            y: 3 + (scheme.height - 6) * modelData.r[1] + 1
                            width: (scheme.width - 6) * modelData.r[2] - 2
                            height: (scheme.height - 6) * modelData.r[3] - 2
                            radius: 3
                            color: zone.containsMouse ? Theme.accent : (Theme.dark ? "#3A403D" : "#CDD4D1")
                            MouseArea {
                                id: zone
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: { layoutPicker.visible = false; WindowLayout.apply(parent.modelData.id) }
                            }
                        }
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
