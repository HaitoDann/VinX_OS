import QtQuick
import Vinx.Controls  // jeu d'icônes de l'aide-mémoire
import Vinx.Studio  // types C++ du module (StudioFile), import explicite requis avant Qt 6.5
import Vinx.Shell
import "qrc:/qt/qml/Vinx/Shell/StudioDocument.js" as Doc
import "qrc:/qt/qml/Vinx/Shell/StudioComponents.js" as Kit

// Vérification d'un document : lecture par le Studio, puis compilation par Qt. Rien n'est exécuté.
QtObject {
    readonly property string guide: Kit.guide(StudioFile.icons)

    // Problèmes [{ line, message, note }] ; note : à savoir, sans que ce soit une erreur.
    function problems(text) {
        let doc
        try { doc = Doc.parse(text) } catch (e) {
            if (e.line === undefined) throw e
            return [{ line: e.line, message: e.message, note: false }]
        }
        const code = Kit.codeIn(doc)
        const foreign = code.filter(c => c.what.indexOf("import ") === 0)
        const notes = code.length ? [{ line: 0, note: true, message: qsTr("code non exécuté par l'aperçu sans accord : %1").arg(code.map(c => c.what).join(", ")) }] : []
        // Un import inconnu pourrait charger un module extérieur : on ne compile pas.
        if (foreign.length) return foreign.map(f => ({ line: 0, note: false, message: qsTr("import non autorisé : %1").arg(f.what.slice(7)) })).concat(notes)
        // « SettingsRow » n'existe que dans Paramètres, où il désigne ListRow.
        return StudioFile.compile(text.replace(/\bSettingsRow\b/g, "ListRow")).map(e => ({ line: e.line, message: e.message, note: false })).concat(notes)
    }
}
