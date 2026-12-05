#pragma once

#include <QKeySequence>
#include <QList>
#include <QString>
#include <QStringList>
#include <QtGlobal>

// Raccourcis clavier modifiables (ADR 0060). Les valeurs par défaut sont aussi écrites par
// session/vinx-session-setup (même identifiants) ; un choix de l'utilisateur est gardé dans
// ~/.config/vinx/shell.ini, groupe [shortcuts], et réappliqué à chaque ouverture de session.
namespace shortcuts {

struct Def {
    const char *id;
    const char *section;     // QT_TRANSLATE_NOOP("Shortcuts", …)
    const char *label;
    const char *component;   // composant kglobalaccel (fichier .desktop pour un service)
    const char *action;      // « _launch » pour un service, nom d'action sinon
    const char *keys;        // PortableText, « \t » entre deux raccourcis
};

inline const QList<Def> &defs()
{
    static const QList<Def> list{
        {"control", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Centre de contrôle"), "org.vinx.shellctl.control.desktop", "_launch", "Meta+A"},
        {"calendar", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Calendrier et notifications"), "org.vinx.shellctl.calendar.desktop", "_launch", "Meta+N"},
        {"clipboard", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Presse-papiers"), "org.vinx.shellctl.clipboard.desktop", "_launch", "Meta+V"},
        {"emoji", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Sélecteur d'emoji"), "org.vinx.shellctl.emoji.desktop", "_launch", "Meta+."},
        {"shortcuts", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Aide-mémoire des raccourcis"), "org.vinx.shellctl.shortcuts.desktop", "_launch", "Meta+F1"},
        {"game", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Superposition de jeu"), "org.vinx.shellctl.game.desktop", "_launch", "Meta+G"},
        {"lock", QT_TRANSLATE_NOOP("Shortcuts", "Bureau"), QT_TRANSLATE_NOOP("Shortcuts", "Verrouiller la session"), "ksmserver", "Lock Session", "Meta+L"},
        {"screenshot", QT_TRANSLATE_NOOP("Shortcuts", "Capture"), QT_TRANSLATE_NOOP("Shortcuts", "Capture d'écran"), "org.vinx.screenshot.desktop", "_launch", "Print\tMeta+Shift+S"},
        {"screenfull", QT_TRANSLATE_NOOP("Shortcuts", "Capture"), QT_TRANSLATE_NOOP("Shortcuts", "Capture de tout l'écran"), "org.vinx.screenshot.desktop", "FullScreen", "Shift+Print"},
        {"record", QT_TRANSLATE_NOOP("Shortcuts", "Capture"), QT_TRANSLATE_NOOP("Shortcuts", "Enregistrer l'écran"), "org.vinx.screenshot.desktop", "Record", "Meta+Shift+R"},
        {"overview", QT_TRANSLATE_NOOP("Shortcuts", "Fenêtres"), QT_TRANSLATE_NOOP("Shortcuts", "Vue d'ensemble des fenêtres"), "kwin", "Overview", "Meta+W"},
        {"showdesktop", QT_TRANSLATE_NOOP("Shortcuts", "Fenêtres"), QT_TRANSLATE_NOOP("Shortcuts", "Afficher le bureau"), "kwin", "Show Desktop", "Meta+D"},
        {"close", QT_TRANSLATE_NOOP("Shortcuts", "Fenêtres"), QT_TRANSLATE_NOOP("Shortcuts", "Fermer la fenêtre"), "kwin", "Window Close", "Alt+F4"},
        {"monitor", QT_TRANSLATE_NOOP("Shortcuts", "Applications"), QT_TRANSLATE_NOOP("Shortcuts", "Moniteur système"), "org.vinx.monitor.desktop", "_launch", "Ctrl+Esc"},
        {"files", QT_TRANSLATE_NOOP("Shortcuts", "Applications"), QT_TRANSLATE_NOOP("Shortcuts", "Fichiers"), "org.vinx.files.desktop", "_launch", "Meta+E"},
        {"terminal", QT_TRANSLATE_NOOP("Shortcuts", "Applications"), QT_TRANSLATE_NOOP("Shortcuts", "Terminal"), "org.vinx.terminal.desktop", "_launch", "Ctrl+Alt+T"},
    };
    return list;
}

inline const Def *find(const QString &id)
{
    for (const Def &d : defs())
        if (QLatin1String(d.id) == id)
            return &d;
    return nullptr;
}

// Raccourcis réservés (non modifiables ici) : pris en compte dans la recherche de conflits.
inline QStringList reserved()
{
    QStringList r{QStringLiteral("Meta"), QStringLiteral("Meta+Space"), QStringLiteral("Meta+Tab"), QStringLiteral("Alt+Tab"),
                  QStringLiteral("Meta+Left"), QStringLiteral("Meta+Right"), QStringLiteral("Meta+Up"),
                  QStringLiteral("Ctrl+Meta+Left"), QStringLiteral("Ctrl+Meta+Right")};
    for (int n = 1; n <= 9; ++n)
        r << QStringLiteral("Meta+%1").arg(n);
    return r;
}

// Combinaison tapée → texte portable (« Meta+Shift+S »), ou "" pour une touche de modification seule.
inline QString fromKey(int key, int modifiers)
{
    switch (key) {
    case Qt::Key_Meta: case Qt::Key_Super_L: case Qt::Key_Super_R: case Qt::Key_Shift: case Qt::Key_Control:
    case Qt::Key_Alt: case Qt::Key_AltGr: case Qt::Key_unknown: case 0:
        return {};
    default:
        break;
    }
    const Qt::KeyboardModifiers mods = Qt::KeyboardModifiers(modifiers) & (Qt::MetaModifier | Qt::ShiftModifier | Qt::ControlModifier | Qt::AltModifier);
    // Une touche « ordinaire » sans modificateur volerait la frappe à toutes les applications.
    const bool special = (key >= Qt::Key_F1 && key <= Qt::Key_F35) || key == Qt::Key_Print || key == Qt::Key_Pause
                         || (key >= Qt::Key_Back && key <= Qt::Key_unknown);
    if (mods == Qt::NoModifier && !special)
        return {};
    return QKeySequence(QKeyCombination(mods, Qt::Key(key))).toString(QKeySequence::PortableText);
}

// Valeur au format de kglobalshortcutsrc : « actuel,défaut,libellé ».
inline QString kglobalEntry(const QString &keys, const QString &def, const QString &label)
{
    return (keys.isEmpty() ? QStringLiteral("none") : keys) + QLatin1Char(',') + def + QLatin1Char(',') + label;
}

} // namespace shortcuts
