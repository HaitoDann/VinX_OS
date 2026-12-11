pragma Singleton
import QtQuick
import Vinx.Theme
import Vinx.System

// État partagé entre la barre et la couche des panneaux (fenêtres distinctes en session réelle).
QtObject {
    // Panneau ouvert : "" | "system" | "control" | "calendar" | "confirm" | "dock" | "windows" | …
    property string openPanel: ""
    // Arrivée sur le bureau (ADR 0061) : vrai pendant l'animation d'ouverture de session.
    // Vrai = bureau « caché » (avant l'animation) ; le passage à faux lance l'animation d'arrivée.
    // Ouverture de session : une fois ; verrouillage : caché pendant le verrouillage, rejoué au retour.
    property bool arriving: Session.firstArrival()
    property Timer arrivalEnd: Timer { running: true; interval: 150; onTriggered: arriving = false }
    property Connections lockEvents: Connections {
        target: Session
        function onScreenLockChanged(locked) {
            if (locked) { arrivalEnd.stop(); arriving = true }
            else arrivalEnd.restart()
        }
    }
    // ---------- Mode Concentration (ADR 0072) ----------
    // Ne pas déranger pour une durée : 25 min, 1 h, jusqu'à demain ou sans fin. Les bulles sont
    // retenues (elles restent dans le calendrier) et un résumé s'affiche à la fin. Le dock est atténué.
    // focus/until : heure de fin en ms depuis 1970, -1 = sans fin, 0 = arrêté (gardé après un redémarrage).
    property real focusUntil: 0
    readonly property bool focusing: focusUntil !== 0
    property real focusNow: Date.now()
    property int _focusStartCount: 0
    property bool _focusScheduled: false        // démarré par la plage programmée
    readonly property int focusRemaining: focusUntil > 0 ? Math.max(0, Math.round((focusUntil - focusNow) / 1000)) : -1
    function focusLabel() {
        if (focusUntil < 0) return ""
        const s = focusRemaining
        if (s >= 3600) return Math.floor(s / 3600) + " h " + String(Math.floor(s % 3600 / 60)).padStart(2, "0")
        return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
    }
    function startFocus(kind, scheduled) {
        const now = new Date()
        let until = -1
        if (kind === "25") until = now.getTime() + 25 * 60000
        else if (kind === "60") until = now.getTime() + 60 * 60000
        else if (kind === "tomorrow") { const t = new Date(now); t.setDate(t.getDate() + 1); t.setHours(8, 0, 0, 0); until = t.getTime() }
        else if (typeof kind === "number") until = kind
        _focusStartCount = Notifications.count
        _focusScheduled = !!scheduled
        focusNow = Date.now()
        focusUntil = until
        Notifications.doNotDisturb = true
        Preferences.setValue("focus/until", until)
        Preferences.setValue("focus/startCount", _focusStartCount)
    }
    function stopFocus() {
        if (!focusing) return
        const held = Math.max(0, Notifications.count - _focusStartCount)
        focusUntil = 0
        _focusScheduled = false
        Preferences.setValue("focus/until", 0)
        Notifications.doNotDisturb = String(Preferences.value("notifications/dnd", false)) === "true" || (presenting && _presentDnd) || gaming
        Notifications.notify("VinX", qsTr("Concentration terminée"),
                             held > 0 ? qsTr("%n notification(s) reçue(s) pendant la concentration : voir le calendrier.", "", held)
                                      : qsTr("Aucune notification pendant la concentration."), "bell")
    }
    function _minutes(hhmm) { const p = String(hhmm).split(":"); return Number(p[0]) * 60 + Number(p[1] || 0) }
    // Plage programmée (Paramètres → Notifications) : vérifiée chaque minute.
    function checkFocusSchedule() {
        if (String(Preferences.value("focus/schedule", false)) !== "true") { if (_focusScheduled) stopFocus(); return }
        const d = new Date(), m = d.getHours() * 60 + d.getMinutes()
        const a = _minutes(Preferences.value("focus/from", "09:00")), b = _minutes(Preferences.value("focus/to", "12:00"))
        const inside = a <= b ? (m >= a && m < b) : (m >= a || m < b)
        if (inside && !focusing) {
            const end = new Date(d); end.setHours(Math.floor(b / 60), b % 60, 0, 0)
            if (end <= d) end.setDate(end.getDate() + 1)
            startFocus(end.getTime(), true)
        } else if (!inside && _focusScheduled) stopFocus()
    }
    property Timer focusTick: Timer {
        running: focusing
        interval: 1000; repeat: true
        onTriggered: { focusNow = Date.now(); if (focusUntil > 0 && focusNow >= focusUntil) stopFocus() }
    }
    property Timer focusScheduleTick: Timer {
        running: true; repeat: true; interval: 60000; triggeredOnStart: true
        onTriggered: checkFocusSchedule()
    }
    property Timer focusRestore: Timer {
        running: true; interval: 200
        onTriggered: {
            const u = Number(Preferences.value("focus/until", 0)) || 0
            if (u === -1 || u > Date.now()) {
                _focusStartCount = Number(Preferences.value("focus/startCount", 0)) || 0
                focusUntil = u
                Notifications.doNotDisturb = true
            } else if (u !== 0) Preferences.setValue("focus/until", 0)
        }
    }

    // ---------- Mode Jeu automatique (ADR 0073) ----------
    // Un jeu (catégorie Game, ou lancé par Steam) en plein écran et actif : bulles coupées, touche Méta
    // seule ignorée, profil d'énergie Performances. Tout revient quand il quitte le plein écran ou
    // n'est plus la fenêtre active. Réglage : gaming/auto (Paramètres → Jeux).
    function isGame(appId) {
        if (!appId) return false
        if (/^steam_app_|^steam$|^com\.valvesoftware\.Steam$/i.test(appId)) return /^steam_app_/i.test(appId)
        const info = Applications.info(appId)
        return (info.categories || []).indexOf("Game") >= 0
    }
    readonly property bool gameDetected: Tasks.backend !== null && !!Tasks.backend.activeFullScreen && isGame(Tasks.backend.activeAppId)
    readonly property bool gaming: gameDetected && Preferences.revision >= 0 && String(Preferences.value("gaming/auto", true)) !== "false"
    property string _profileBefore: ""
    onGamingChanged: {
        if (gaming) {
            Notifications.doNotDisturb = true
            if (String(Preferences.value("gaming/performance", true)) !== "false") {
                _profileBefore = Session.capture("powerprofilesctl", ["get"]).trim()
                if (_profileBefore !== "" && _profileBefore !== "performance") Session.run("powerprofilesctl", ["set", "performance"])
            }
        } else {
            Notifications.doNotDisturb = String(Preferences.value("notifications/dnd", false)) === "true" || focusing || (presenting && _presentDnd)
            if (_profileBefore !== "" && _profileBefore !== "performance") Session.run("powerprofilesctl", ["set", _profileBefore])
            _profileBefore = ""
        }
    }

    // ---------- Mode Présentation (ADR 0072) ----------
    // Lancé depuis la bulle de branchement d'un écran ; s'arrête au débranchement.
    property bool presenting: false
    property bool presentHideIcons: false
    property bool _presentDnd: false
    function startPresenting(hideNotifications, noSleep, hideIcons) {
        presenting = true
        _presentDnd = hideNotifications
        presentHideIcons = hideIcons
        if (hideNotifications) Notifications.doNotDisturb = true
        if (noSleep) Session.inhibitIdle(true, qsTr("Présentation en cours"))
    }
    function stopPresenting() {
        if (!presenting) return
        presenting = false
        presentHideIcons = false
        Session.inhibitIdle(false)
        if (_presentDnd && !focusing && !gaming) Notifications.doNotDisturb = String(Preferences.value("notifications/dnd", false)) === "true"
        _presentDnd = false
    }

    property rect anchorRect
    // Écran où s'ouvre le panneau (multi-écran) ; "" = écran principal.
    property string screenName: ""
    // Action en attente de confirmation : "poweroff" | "reboot" | "logout"
    property string pendingAction: ""
    // Menu contextuel du dock : { index, name, running, pinned }
    property var dockMenu: ({})

    function toggle(name, rect, screen) {
        if (openPanel === name && screenName === (screen || "")) { close(); return }
        anchorRect = rect
        screenName = screen || ""
        openPanel = name
    }
    // Menu global : action racine (QAction) du menu ouvert.
    property var appMenuAction: null
    function openAppMenu(rect, action, screen) {
        anchorRect = rect; screenName = screen || ""; appMenuAction = action
        openPanel = ""; openPanel = "appmenu"
    }
    function close() { openPanel = ""; pendingAction = "" }
    // Boîte d'extinction : « all », « poweroff », « reboot » ou « logout ».
    property string powerAction: "all"
    function askPower(action) {
        powerAction = action || "all"
        anchorRect = Qt.rect(0, 0, 0, 0)
        screenName = ""
        openPanel = ""
        openPanel = "power"
    }
    // Demande d'association Bluetooth (ADR 0062), au centre de l'écran principal.
    function askBluetooth() {
        anchorRect = Qt.rect(0, 0, 0, 0)
        screenName = ""
        if (openPanel !== "bluetooth") openPanel = "bluetooth"
    }
    function confirm(action) { pendingAction = action; openPanel = "confirm" }
    // Zone de notification (ADR 0057) : élément dont le menu est ouvert.
    property string trayKey: ""
    function openTrayMenu(rect, key, screen) { anchorRect = rect; screenName = screen || ""; trayKey = key; openPanel = ""; openPanel = "tray" }
    function openDesktopMenu(rect, screen) { anchorRect = rect; screenName = screen || ""; openPanel = "desktop" }
    // Clic droit sur une icône du bureau (ADR 0067) : { path, name, isDir }.
    property var desktopItem: ({})
    function openDesktopItemMenu(rect, item, screen) { desktopItem = item; anchorRect = rect; screenName = screen || ""; openPanel = ""; openPanel = "desktopitem" }
    // Thème de fenêtre VinX (ADR 0024) : régénéré seulement quand l'accent ou le thème change
    // (un seul appel même avec plusieurs écrans).
    property string _windowThemeKey: ""
    function syncWindowTheme(accent, ink, dark) {
        const key = accent + ink + dark
        if (key === _windowThemeKey || Session.environment("VINX_SESSION") !== "1") return
        _windowThemeKey = key
        const args = ["--accent", accent, "--ink", ink, "--reconfigure"]
        if (dark) args.push("--dark")
        Session.run("vinx-window-theme", args)
    }
    // Sons système VinX (ADR 0078) : réglage Paramètres → Son ; muets en concentration, jeu,
    // présentation et « Ne pas déranger » (sauf l'ouverture de session).
    function playSound(name) {
        if (String(Preferences.value("sound/system", true)) === "false" || Session.environment("VINX_SESSION") !== "1") return
        if (name !== "login" && (focusing || gaming || presenting || Notifications.doNotDisturb)) return
        Session.playSound(name)
    }
    // Applications GTK (ADR 0052) : écrit seulement quand l'apparence change.
    property string _gtkKey: ""
    function syncGtk(dark, accentId, fill, ink) {
        const key = [dark, accentId, fill, ink].join(" ")
        if (key === _gtkKey || Session.environment("VINX_SESSION") !== "1") return
        _gtkKey = key
        Session.syncGtk(dark, accentId, fill, ink)
    }
    // Écran de connexion (ADR 0041) : même clair/sombre et même accent que la session. pkexec ne demande
    // pas de mot de passe (action org.vinx.greeter-sync) ; appelé seulement quand la valeur change.
    function syncGreeter(dark, accentId) {
        const value = (dark ? "dark " : "light ") + accentId
        if (Session.environment("VINX_SESSION") !== "1" || String(Preferences.value("appearance/greeter", "")) === value) return
        Preferences.setValue("appearance/greeter", value)
        Session.run("pkexec", ["/usr/lib/vinx/vinx-greeter-sync", dark ? "dark" : "light", accentId])
    }

    // Couleur des espaces (ADR 0044, étape 2) : identifiant d'accent par espace (clé : identifiant
    // KWin du bureau), « » = accent global (vert par défaut). Préférence spaces/colors (JSON).
    property bool spaceTinted: false        // l'espace courant a sa propre couleur (indicateur, sans effet visuel sur le fond)
    readonly property var spaceColors: { Preferences.revision; try { return JSON.parse(String(Preferences.value("spaces/colors", "{}"))) || {} } catch (e) { return {} } }
    function spaceColorAt(i) {
        const b = Tasks.backend
        const id = b && b.desktopIds ? b.desktopIds[i] : undefined
        const c = id !== undefined ? spaceColors[id] : undefined
        return c && Theme.accents.some(a => a.id === c) ? c : ""
    }
    function setSpaceColorAt(i, accentId) {
        const b = Tasks.backend
        if (!b || !b.desktopIds || b.desktopIds[i] === undefined) return
        const m = Object.assign({}, spaceColors)
        const ids = b.desktopIds
        for (const k in m) if (ids.indexOf(k) < 0) delete m[k]      // espaces supprimés
        if (accentId) m[ids[i]] = accentId; else delete m[ids[i]]
        Preferences.setValue("spaces/colors", JSON.stringify(m))
    }
    readonly property bool anySpaceColored: Object.keys(spaceColors).length > 0
    // Couleur affichée pour l'espace i : la sienne, sinon l'accent global (vert par défaut).
    function spaceFillOrGlobal(i) {
        const f = spaceFill(i)
        if (f !== "") return f
        const id = String(Preferences.value("appearance/resolvedAccent", ""))
        return (Theme.accents.find(a => a.id === id) || Theme.accents[0]).fill
    }
    function spaceFill(i) {
        const c = spaceColorAt(i)
        const e = c ? Theme.accents.find(a => a.id === c) : null
        return e ? e.fill : ""
    }

    // Liste des fenêtres d'une application du dock : { index, name }
    property var windowList: ({})
    function openWindowList(index, name, rect, screen) {
        if (openPanel === "windows" && windowList.index === index) { close(); return }
        windowList = { index: index, name: name }
        anchorRect = rect
        screenName = screen || ""
        openPanel = "windows"
    }
    function openDockMenu(index, name, running, pinned, rect, screen) {
        dockMenu = { index: index, name: name, running: running, pinned: pinned }
        anchorRect = rect
        screenName = screen || ""
        openPanel = "dock"
    }
}
