import QtQuick
import Vinx.Theme

// Heure ou date tenue à jour, dans la langue de l'interface (widgets, VinX Studio : ADR 0084).
Label {
    id: root
    property string format: "HH:mm"
    property date now: new Date()
    text: { const s = now.toLocaleString(Qt.locale(), format); return s.charAt(0).toUpperCase() + s.slice(1) }

    // Se règle sur le début de la minute suivante ; rien ne tourne si le texte est caché.
    Timer {
        running: root.visible; repeat: true; triggeredOnStart: true
        interval: 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 50
        onTriggered: root.now = new Date()
    }
}
