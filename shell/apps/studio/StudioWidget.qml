import QtQuick
import Vinx.Theme
import Vinx.Controls

// Cadre d'un widget dans l'aperçu : même apparence que Vinx.Shell/Widget, sans déplacement ni
// position enregistrée dans les préférences.
Surface {
    id: w
    default property alias content: body.data
    property int padding: Theme.space4
    kind: Surface.Glass
    elevation: 1
    radius: Theme.radiusXl
    width: 260
    height: Math.max(40, body.childrenRect.height + padding * 2)
    Item {
        id: body
        x: w.padding; y: w.padding
        width: w.width - w.padding * 2
        height: childrenRect.height
    }
}
