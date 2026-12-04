import QtQuick
import Vinx.Theme

// Ligne de liste groupée (ADR 0064, partagée par toutes les applications VinX : ADR 0065) : les lignes qui se suivent forment une seule surface
// arrondie, séparées par un trait fin décalé ; un intitulé ou un autre élément entre deux lignes
// commence un nouveau groupe. Libellé (et description) à gauche, contrôle à droite.
Item {
    id: row
    readonly property bool settingsRow: true
    property string title
    property string description
    default property alias control: slot.data
    width: parent ? parent.width : 400

    // Voisins visibles (les éléments de hauteur nulle, comme un Repeater, sont ignorés).
    function neighbour(step) {
        if (!parent) return null
        const c = parent.children
        let i = -1
        for (let k = 0; k < c.length; ++k) if (c[k] === row) { i = k; break }
        for (let k = i + step; i >= 0 && k >= 0 && k < c.length; k += step) {
            const it = c[k]
            if (!it.visible || it.height <= 0) continue
            return it.settingsRow === true ? it : null
        }
        return null
    }
    readonly property bool first: { parent ? parent.children.length : 0; return neighbour(-1) === null }
    readonly property bool last: { parent ? parent.children.length : 0; return neighbour(1) === null }
    // Écart entre deux groupes ; l'espacement éventuel de la colonne est comblé à l'intérieur d'un groupe.
    readonly property real gap: last ? Theme.space3 : 0
    readonly property real parentSpacing: parent && parent.spacing !== undefined ? parent.spacing : 0
    height: Math.max(52, texts.implicitHeight + 28) + gap   // 14 px au-dessus et au-dessous (ADR 0071)

    Rectangle {
        id: card
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom
                  topMargin: row.first ? 0 : -row.parentSpacing; bottomMargin: row.gap }
        radius: Theme.radiusLg
        color: Theme.surfaceGroup
        // Coins carrés là où le groupe continue.
        Rectangle { visible: !row.first; anchors { left: parent.left; right: parent.right; top: parent.top } height: parent.radius; color: parent.color }
        Rectangle { visible: !row.last; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.radius; color: parent.color }
        // Trait fin entre deux lignes, décalé comme une liste de téléphone.
        Rectangle {
            visible: !row.last
            anchors { left: parent.left; leftMargin: Theme.space4; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.border
        }
    }
    Column {
        id: texts
        anchors { left: card.left; leftMargin: Theme.space4; verticalCenter: card.verticalCenter; verticalCenterOffset: row.first ? 0 : row.parentSpacing / 2; right: slot.left; rightMargin: Theme.space4 }
        spacing: 3
        // Intitulé 14 medium, description 13 lisible (ADR 0071).
        Label { text: row.title; font.pixelSize: Theme.fsRow; font.weight: Font.Medium; width: parent.width }
        Label { visible: row.description !== ""; text: row.description; level: Label.Secondary; font.pixelSize: Theme.fsMd; lineHeight: 1.15; width: parent.width; wrapMode: Text.WordWrap }
    }
    Item {
        id: slot
        anchors { right: card.right; rightMargin: Theme.space4; verticalCenter: texts.verticalCenter }
        width: childrenRect.width; height: childrenRect.height
    }
}
