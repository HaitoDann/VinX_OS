import QtQuick
import Vinx.Theme
import Vinx.Controls
import Vinx.System
import Vinx.Shell
import QtQuick.Dialogs

// Paramètres de VinX OS. Les réglages sont enregistrés dans les préférences partagées :
// le shell les applique immédiatement.
Window {
    // En-tête intégré (ADR 0064) : pas de barre de titre KWin ; pastilles et déplacement dans la fenêtre.
    // Paramètres → Apparence permet de revenir à la barre de titre classique (windows/integratedTitle).
    readonly property bool integratedTitle: String(Preferences.value("windows/integratedTitle", true)) !== "false"
    flags: integratedTitle ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window
    id: win
    width: 940; height: 680
    minimumWidth: 760; minimumHeight: 480
    visible: true
    title: qsTr("Paramètres")
    color: Theme.surfaceWindow

    property string startPage: ""
    AppearanceSync {}

    readonly property int rev: Preferences.revision
    // Réglages KDE (kreadconfig6 / kwriteconfig6) : groupes imbriqués « A/B ».
    function kread(file, groups, key, def) {
        const args = ["--file", file]
        groups.split("/").forEach(g => { args.push("--group"); args.push(g) })
        args.push("--key"); args.push(key); args.push("--default"); args.push(String(def))
        return Session.capture("kreadconfig6", args).trim() || String(def)
    }
    function kwrite(file, groups, key, value) {
        const args = ["--file", file]
        groups.split("/").forEach(g => { args.push("--group"); args.push(g) })
        args.push("--key"); args.push(key); args.push(String(value))
        Session.capture("kwriteconfig6", args)
    }
    function pref(key, def) { rev; return Preferences.value(key, def) }
    function on(key, def) { const v = pref(key, def); return v === true || v === "true" }

    readonly property var pages: [
        { id: "appearance", title: qsTr("Apparence"), icon: "sun", section: qsTr("Personnalisation") },
        { id: "wallpaper", title: qsTr("Fond d'écran"), icon: "image", section: qsTr("Personnalisation") },
        { id: "desktop", title: qsTr("Bureau"), icon: "grid", section: qsTr("Personnalisation") },
        { id: "dock", title: qsTr("Dock"), icon: "folder", section: qsTr("Personnalisation") },
        { id: "notifications", title: qsTr("Notifications"), icon: "bell", section: qsTr("Personnalisation") },
        { id: "office", title: qsTr("Bureautique"), icon: "doc", section: qsTr("Personnalisation") },
        { id: "displays", title: qsTr("Écrans"), icon: "monitor", section: qsTr("Matériel") },
        { id: "sound", title: qsTr("Son"), icon: "volume", section: qsTr("Matériel") },
        { id: "power", title: qsTr("Énergie"), icon: "bolt", section: qsTr("Matériel") },
        { id: "network", title: qsTr("Réseau"), icon: "globe", section: qsTr("Matériel") },
        { id: "bluetooth", title: qsTr("Bluetooth"), icon: "bluetooth", section: qsTr("Matériel") },
        { id: "printers", title: qsTr("Imprimantes"), icon: "printer", section: qsTr("Matériel") },
        { id: "drivers", title: qsTr("Pilotes"), icon: "chip", section: qsTr("Matériel") },
        { id: "games", title: qsTr("Jeux"), icon: "gamepad", section: qsTr("Matériel") },
        { id: "accessibility", title: qsTr("Accessibilité"), icon: "eye", section: qsTr("Système") },
        { id: "keyboard", title: qsTr("Clavier"), icon: "keyboard", section: qsTr("Système") },
        { id: "defaultapps", title: qsTr("Applications par défaut"), icon: "grid", section: qsTr("Système") },
        { id: "storage", title: qsTr("Stockage"), icon: "drive", section: qsTr("Système") },
        { id: "datetime", title: qsTr("Date et heure"), icon: "calendar", section: qsTr("Système") },
        { id: "agenda", title: qsTr("Agenda"), icon: "calendar", section: qsTr("Système") },
        { id: "users", title: qsTr("Utilisateurs"), icon: "user", section: qsTr("Système") },
        { id: "backup", title: qsTr("Sauvegarde"), icon: "drive", section: qsTr("Système") },
        { id: "troubleshoot", title: qsTr("Dépannage"), icon: "shield", section: qsTr("Système") },
        { id: "updates", title: qsTr("Mises à jour"), icon: "restart", section: qsTr("Système") },
        { id: "about", title: qsTr("À propos"), icon: "info", section: qsTr("Système") }
    ]
    // La page est choisie une fois la fenêtre construite (et non par liaison) : chaque page charge
    // ses données quand elle devient visible (onVisibleChanged), y compris la page de départ (--page).
    property string page: ""
    // Recherche de la barre latérale : sans accents ni majuscules.
    function plain(t) { return String(t).normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase() }
    readonly property var filteredPages: searchInput.text === "" ? pages
        : pages.filter(p => plain(p.title).indexOf(plain(searchInput.text)) >= 0 || plain(p.section).indexOf(plain(searchInput.text)) >= 0)
    function isPage(id) { return pages.some(p => p.id === id) }
    Component.onCompleted: page = isPage(startPage) ? startPage : "appearance"

    // ---------- Barre latérale ----------
    Rectangle {
        id: sidebar
        width: 220
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: "transparent"
        FloatingSidebar { id: floating }   // ADR 0076 : barre latérale flottante, boutons de fenêtre dans son coin
        Label { id: sideTitle; text: qsTr("Paramètres"); font.pixelSize: Theme.fsXl; font.weight: Font.DemiBold; height: 40; x: Theme.space3 + Theme.space2; y: floating.topInset - 4 }
        // Recherche : filtre les pages par nom (et mots-clés évidents).
        Rectangle {
            id: searchBox
            anchors { top: sideTitle.bottom; left: parent.left; right: parent.right; margins: Theme.space3 + floating.inset; topMargin: Theme.space1 }
            height: 32; radius: Theme.radiusSm
            color: Theme.surfaceGlassStrong
            border.width: searchInput.activeFocus ? 2 : 1
            border.color: searchInput.activeFocus ? Theme.accent : Theme.border
            Icon { id: searchIcon; name: "search"; width: 14; height: 14; color: Theme.textTertiary; anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter } }
            TextInput {
                id: searchInput
                objectName: "settingsSearch"
                anchors { left: searchIcon.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                font.family: Theme.fontFamily; font.pixelSize: Theme.fsSm
                color: Theme.text; selectByMouse: true; clip: true
                Accessible.name: qsTr("Rechercher un réglage")
                onAccepted: if (win.filteredPages.length > 0) win.page = win.filteredPages[0].id
            }
            Label { visible: searchInput.text === ""; text: qsTr("Rechercher"); level: Label.Tertiary; font.pixelSize: Theme.fsSm; anchors { left: searchInput.left; verticalCenter: parent.verticalCenter } }
        }
        ListView {
            anchors { top: searchBox.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: Theme.space3 + floating.inset; topMargin: Theme.space2 }
            clip: true
            spacing: 1
            boundsBehavior: Flickable.StopAtBounds
            model: win.filteredPages
            section.property: "section"
            section.delegate: Label {
                required property string section
                text: section; level: Label.Tertiary; font.pixelSize: Theme.fsXs
                height: 28; leftPadding: Theme.space2; verticalAlignment: Text.AlignBottom; bottomPadding: 4
            }
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width; height: 30
                radius: Theme.radiusSm
                readonly property bool active: win.page === modelData.id
                color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : navMouse.containsMouse ? Theme.surfaceHover : "transparent"
                Row {
                    anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    spacing: Theme.space2
                    Icon { name: modelData.icon; color: parent.parent.active ? Theme.accentText : Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: modelData.title; color: parent.parent.active ? Theme.accentText : Theme.text; font.weight: parent.parent.active ? Font.DemiBold : Font.Normal }
                }
                MouseArea { id: navMouse; anchors.fill: parent; hoverEnabled: true; onClicked: win.page = modelData.id }
            }
        }
    }

    // ---------- Contenu ----------
    Flickable {
        // Bande du haut réservée aux billes (fenêtre à titre intégré) : le contenu défile dessous sans les toucher.
        anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: chrome.visible ? chrome.titleHeight : 0 }
        contentHeight: content.height + Theme.space6 * 2
        clip: true
        Column {
            id: content
            x: Theme.space6; y: chrome.visible ? Theme.space1 : Theme.space6
            width: parent.width - Theme.space6 * 2
            spacing: Theme.space2

            Label { text: win.pages.find(p => p.id === win.page).title; font.pixelSize: Theme.fsTitle; font.weight: Font.DemiBold; height: 44 }

            // Apparence
            Column {
                visible: win.page === "appearance"
                width: parent.width
                // Langue de l'interface (ADR 0034) : VinX tout de suite à la réouverture des applications ;
                // KDE et les autres applications à la prochaine ouverture de session.
                SettingsRow {
                    title: qsTr("Langue")
                    description: qsTr("Applications VinX : à leur prochaine ouverture. Reste du système : à la prochaine ouverture de session.")
                    SegmentedControl {
                        readonly property var codes: ["", "fr", "en"]
                        model: [qsTr("Automatique"), "Français", "English"]
                        currentIndex: Math.max(0, codes.indexOf(String(win.pref("interface/language", ""))))
                        onActivated: (i) => {
                            Preferences.setValue("interface/language", codes[i])
                            const kde = codes[i] === "en" ? "en_GB:en" : codes[i] === "fr" ? "fr_FR:fr" : ""
                            if (kde) Session.run("kwriteconfig6", ["--file", "plasma-localerc", "--group", "Translations", "--key", "LANGUAGE", kde])
                            else Session.run("kwriteconfig6", ["--file", "plasma-localerc", "--group", "Translations", "--key", "LANGUAGE", "--delete"])
                        }
                    }
                }
                SettingsRow {
                    title: qsTr("Thème")
                    description: qsTr("S'applique à la barre, au dock et aux fenêtres des applications.")
                    SegmentedControl {
                        model: [qsTr("Clair"), qsTr("Sombre")]
                        currentIndex: Theme.dark ? 1 : 0
                        onActivated: (i) => Preferences.setValue("appearance/dark", i === 1)
                    }
                }
                // En-tête intégré des fenêtres VinX (ADR 0064).
                SettingsRow {
                    title: qsTr("En-tête intégré des fenêtres VinX")
                    description: qsTr("Titre et boutons dans la barre d'outils des applications VinX. Désactivé : barre de titre classique (à la prochaine ouverture).")
                    Switch { checked: win.on("windows/integratedTitle", true); onToggled: (c) => Preferences.setValue("windows/integratedTitle", c) }
                }
                // Coins de l'écran arrondis (ADR 0061).
                SettingsRow {
                    title: qsTr("Coins de l'écran arrondis")
                    description: qsTr("Arrondit les quatre angles de l'écran, comme sur un téléphone.")
                    Switch { checked: win.on("appearance/roundCorners", true); onToggled: (c) => Preferences.setValue("appearance/roundCorners", c) }
                }
                // Effet verre (ADR 0061).
                SettingsRow {
                    title: qsTr("Effet verre")
                    description: qsTr("Barre, dock, menus et bulles translucides et floutés. Désactivé : surfaces pleines (un peu moins gourmand sur batterie).")
                    Switch { checked: win.on("appearance/glass", true); onToggled: (c) => Preferences.setValue("appearance/glass", c) }
                }
                SettingsRow {
                    title: qsTr("Couleur d'accent")
                    description: String(win.pref("appearance/accent", "")) === "auto"
                        ? qsTr("Automatique : %1, d'après le fond d'écran.").arg(Theme.accentEntry.name)
                        : qsTr("Boutons principaux, éléments actifs, sélection et logo du fond « VinX Logo ».")
                }
                Flow {
                    id: accentPicker
                    width: parent.width
                    spacing: Theme.space1
                    topPadding: Theme.space3
                    bottomPadding: Theme.space4
                    readonly property string chosen: { const v = String(win.pref("appearance/accent", "")); return v === "" ? Theme.accents[0].id : v }
                    Repeater {
                        model: Theme.accents.concat([{ id: "auto", name: qsTr("Automatique"), fill: "" }])
                        Column {
                            required property var modelData
                            readonly property bool current: accentPicker.chosen === modelData.id
                            width: 66
                            spacing: Theme.space1
                            Rectangle {
                                id: chip
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 36; height: 36; radius: 18
                                color: parent.modelData.fill !== "" ? parent.modelData.fill : Theme.surfaceSunken
                                border.width: 1
                                border.color: Qt.rgba(0, 0, 0, 0.12)
                                // « Automatique » : quatre pastilles du nuancier.
                                Grid {
                                    visible: chip.parent.modelData.id === "auto"
                                    anchors.centerIn: parent
                                    columns: 2
                                    spacing: 2
                                    Repeater {
                                        model: ["lagon", "ambre", "framboise", "vert"]
                                        Rectangle {
                                            required property string modelData
                                            width: 11; height: 11; radius: 5.5
                                            color: Theme.accents.find(a => a.id === modelData).fill
                                        }
                                    }
                                }
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 44; height: 44; radius: 22
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Theme.text
                                    visible: chip.parent.current
                                }
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: chip.parent.modelData.name
                                Accessible.checked: chip.parent.current
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Preferences.setValue("appearance/accent", chip.parent.modelData.id)
                                }
                            }
                            Label {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: parent.modelData.name
                                font.pixelSize: Theme.fsXs
                                level: parent.current ? Label.Primary : Label.Secondary
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                // Espaces de travail colorés (ADR 0044) : leur couleur remplace l'accent sur le bureau.
                SettingsRow {
                    readonly property var spaceColors: { try { return JSON.parse(String(win.pref("spaces/colors", "{}"))) || {} } catch (e) { return {} } }
                    visible: Object.keys(spaceColors).length > 0
                    title: qsTr("Vos espaces de travail ont leur propre couleur")
                    description: qsTr("Sur un espace coloré, sa couleur remplace la couleur d'accent sur le bureau (barre, dock, logo du fond).")
                    Button { text: qsTr("Utiliser la couleur d'accent partout"); onClicked: Preferences.setValue("spaces/colors", "{}") }
                }
            }

            // Bureautique (ADR 0029)
            Column {
                visible: win.page === "office"
                width: parent.width
                onVisibleChanged: if (visible) Office.refresh()
                SettingsRow {
                    title: qsTr("Format des nouveaux documents")
                    description: Office.format === "msoffice"
                        ? qsTr("Word (.docx), Excel (.xlsx), PowerPoint (.pptx) : s'ouvrent partout, sans conversion.")
                        : qsTr("OpenDocument (.odt, .ods, .odp) : format libre et ouvert de LibreOffice.")
                    SegmentedControl {
                        objectName: "officeFormat"
                        model: [qsTr("Microsoft Office"), qsTr("OpenDocument")]
                        currentIndex: Office.format === "odf" ? 1 : 0
                        onActivated: (i) => Office.setFormat(i === 0 ? "msoffice" : "odf")
                    }
                }
                Label {
                    visible: Office.libreOfficeInstalled && Office.libreOfficeRunning()
                    width: parent.width; wrapMode: Text.WordWrap; topPadding: Theme.space2
                    level: Label.Secondary; font.pixelSize: Theme.fsSm
                    text: qsTr("LibreOffice est ouvert : fermez-le pour que le changement soit pris en compte.")
                }
                SettingsRow {
                    title: qsTr("Polices compatibles Microsoft Office")
                    description: Office.missingFonts.length === 0
                        ? qsTr("Installées : les documents gardent la même mise en page que sous Word et Excel (Calibri, Cambria, Arial, Times New Roman…).")
                        : qsTr("Manquantes : %1. Sans elles, la mise en page des documents Word peut changer.").arg(Office.missingFonts.join(", "))
                    Button {
                        visible: Office.missingFonts.length > 0
                        text: qsTr("Installer")
                        variant: Button.Primary
                        enabled: !DebianPackages.busy
                        onClicked: DebianPackages.installPackages(["fonts-crosextra-carlito", "fonts-crosextra-caladea", "fonts-liberation"], qsTr("Polices compatibles"))
                    }
                }
                Connections { target: DebianPackages; function onFinished() { Office.refresh() } }
            }

            // Fond d'écran
            Flow {
                visible: win.page === "wallpaper"
                width: parent.width
                spacing: Theme.space4
                id: wallFlow
                property int added: 0
                Repeater {
                    model: { wallFlow.added; return Session.wallpapers() }
                    Column {
                        required property var modelData
                        readonly property bool current: String(win.pref("desktop/wallpaper", "/usr/share/wallpapers/VinX-Logo/contents/images/3840x2160.png")) === modelData.path
                        spacing: Theme.space2
                        Rectangle {
                            width: 200; height: 112; radius: Theme.radiusMd
                            color: Theme.surfaceSunken
                            border.width: parent.current ? 2 : 1
                            border.color: parent.current ? Theme.accentForeground : Theme.border
                            // « VinX Logo » : aperçu en direct, à la couleur d'accent.
                            readonly property var logoMatch: /\/VinX-Logo(-Sombre)?\//.exec(modelData.path)
                            LogoWallpaper {
                                anchors { fill: parent; margins: 3 }
                                visible: parent.logoMatch !== null
                                dark: parent.logoMatch !== null && parent.logoMatch[1] !== undefined ? true : Theme.dark
                            }
                            Image {
                                anchors { fill: parent; margins: 3 }
                                visible: parent.logoMatch === null
                                source: parent.logoMatch === null ? "file://" + modelData.preview : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(400, 224)
                                asynchronous: true
                            }
                            MouseArea { anchors.fill: parent; onClicked: Preferences.setValue("desktop/wallpaper", modelData.path) }
                        }
                        Label { text: modelData.name; level: parent.current ? Label.Primary : Label.Secondary; font.pixelSize: Theme.fsSm; width: 200 }
                    }
                }
                // Image personnelle : copiée dans ~/.local/share/wallpapers puis choisie.
                Column {
                    spacing: Theme.space2
                    Rectangle {
                        width: 200; height: 112; radius: Theme.radiusMd
                        color: addArea.containsMouse ? Theme.surfaceSunken : "transparent"
                        border.width: 1; border.color: Theme.borderStrong
                        Label { anchors.centerIn: parent; text: "+"; font.pixelSize: 32; level: Label.Secondary }
                        MouseArea { id: addArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wallDialog.open() }
                    }
                    Label { text: qsTr("Ajouter une image…"); level: Label.Secondary; font.pixelSize: Theme.fsSm; width: 200 }
                }
                FileDialog {
                    id: wallDialog
                    title: qsTr("Choisir un fond d'écran")
                    nameFilters: [qsTr("Images (*.png *.jpg *.jpeg *.webp)")]
                    onAccepted: {
                        const path = Session.addWallpaper(selectedFile)
                        if (path !== "") { Preferences.setValue("desktop/wallpaper", path); wallFlow.added++ }
                    }
                }
            }

            // Bureau
            Column {
                visible: win.page === "desktop"
                width: parent.width
                SettingsRow {
                    title: qsTr("Icônes sur le bureau")
                    description: qsTr("Affiche le contenu du dossier « Bureau ». Clic droit sur le bureau → Nouveau pour y créer un document.")
                    Switch { checked: win.on("desktop/icons", true); onToggled: (c) => Preferences.setValue("desktop/icons", c) }
                }
                SettingsRow { title: qsTr("Widget Horloge"); Switch { checked: win.on("widgets/clock", true); onToggled: (c) => Preferences.setValue("widgets/clock", c) } }
                SettingsRow { title: qsTr("Widget Calendrier"); Switch { checked: win.on("widgets/calendar", false); onToggled: (c) => Preferences.setValue("widgets/calendar", c) } }
                SettingsRow { title: qsTr("Widget Prochains rendez-vous"); description: qsTr("Agendas : Paramètres → Agenda."); Switch { checked: win.on("widgets/agenda", false); onToggled: (c) => Preferences.setValue("widgets/agenda", c) } }
                SettingsRow { title: qsTr("Widget Note rapide"); Switch { checked: win.on("widgets/note", false); onToggled: (c) => Preferences.setValue("widgets/note", c) } }
                // Bureaux virtuels (ADR 0030) : nombre et noms, sans le module KDE.
                SettingsRow {
                    title: qsTr("Bureaux virtuels")
                    description: qsTr("Plusieurs bureaux pour ranger vos fenêtres (Ctrl + Méta + ← / → pour passer de l'un à l'autre).")
                    Row {
                        spacing: Theme.space2
                        Button { text: "−"; enabled: Tasks.backend.desktopCount > 1; onClicked: Tasks.backend.removeDesktop() }
                        Label { objectName: "desktopCount"; text: Tasks.backend.desktopCount; width: 24; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold }
                        Button { text: "+"; enabled: Tasks.backend.desktopCount < 6; onClicked: Tasks.backend.addDesktop() }
                    }
                }
                Repeater {
                    model: Tasks.backend.desktopNames || []
                    SettingsRow {
                        required property string modelData
                        required property int index
                        title: qsTr("Nom du bureau %1").arg(index + 1)
                        Rectangle {
                            width: 220; height: 32; radius: Theme.radiusSm
                            color: Theme.surfaceSunken
                            border.width: nameField.activeFocus ? 2 : 1
                            border.color: nameField.activeFocus ? Theme.accentForeground : Theme.border
                            TextInput {
                                id: nameField
                                anchors { fill: parent; leftMargin: Theme.space2; rightMargin: Theme.space2 }
                                verticalAlignment: TextInput.AlignVCenter
                                text: modelData
                                color: Theme.text
                                font.pixelSize: Theme.fsMd
                                selectByMouse: true
                                onEditingFinished: if (text.trim() && text !== modelData) Tasks.backend.renameDesktop(index, text.trim())
                            }
                        }
                    }
                }
            }

            // Dock
            Column {
                visible: win.page === "dock"
                width: parent.width
                SettingsRow {
                    title: qsTr("Taille des icônes")
                    description: qsTr("%1 px").arg(Math.round(sizeSlider.value))
                    Slider {
                        id: sizeSlider
                        width: 220
                        from: 40; to: 64; stepSize: 2; snap: true
                        value: Number(win.pref("dock/iconSize", Theme.dockIcon))
                        onMoved: (v) => Preferences.setValue("dock/iconSize", Math.round(v))
                    }
                }
                SettingsRow {
                    title: qsTr("Position")
                    SegmentedControl {
                        model: [qsTr("En bas"), qsTr("À gauche")]
                        currentIndex: String(win.pref("dock/position", "bottom")) === "left" ? 1 : 0
                        onActivated: (i) => Preferences.setValue("dock/position", i === 1 ? "left" : "bottom")
                    }
                }
                SettingsRow { title: qsTr("Agrandissement au survol"); Switch { checked: win.on("dock/magnify", true); onToggled: (c) => Preferences.setValue("dock/magnify", c) } }
                SettingsRow {
                    title: qsTr("Masquer le dock")
                    description: qsTr("Masqué, le dock réapparaît quand le pointeur touche le bas de l'écran.")
                    SegmentedControl {
                        readonly property string mode: {
                            const m = String(win.pref("dock/hide", ""))
                            if (m === "never" || m === "fullscreen" || m === "always") return m
                            return win.on("dock/autohide", false) ? "always" : "fullscreen"
                        }
                        model: [qsTr("Jamais"), qsTr("En plein écran"), qsTr("Toujours")]
                        currentIndex: ["never", "fullscreen", "always"].indexOf(mode)
                        onActivated: (i) => Preferences.setValue("dock/hide", ["never", "fullscreen", "always"][i])
                    }
                }
                // Dock modulable (ADR 0084, éditeur revu en 0.64) : aperçu cliquable, puis ajout de modules.
                Item {
                    id: dockMods
                    width: 1; height: 0
                    readonly property var names: ({ launcher: qsTr("Lanceur"), apps: qsTr("Applications"), media: qsTr("Lecture en cours"),
                                                    clock: qsTr("Horloge"), status: qsTr("Wi-Fi, son, batterie"), downloads: qsTr("Téléchargements"),
                                                    trash: qsTr("Corbeille"), separator: qsTr("Séparateur") })
                    readonly property var icons: ({ launcher: "grid", apps: "home", media: "music", clock: "calendar", status: "wifi",
                                                    downloads: "download", trash: "trash", separator: "minus" })
                    readonly property var descriptions: ({ launcher: qsTr("Ouvre la recherche et les applications."), apps: qsTr("Applications épinglées et fenêtres ouvertes. Toujours présent."),
                                                           media: qsTr("Titre en cours, lecture et pause, visible pendant la lecture."), clock: qsTr("Un clic ouvre l'agenda."),
                                                           status: qsTr("Un clic ouvre le centre de contrôle."), downloads: qsTr("Ouvre le dossier Téléchargements."),
                                                           trash: qsTr("Déposez-y des fichiers pour les supprimer."), separator: qsTr("Petit trait entre deux groupes.") })
                    readonly property var layoutHelp: ({ compact: qsTr("Tous les modules dans un seul dock, au centre."),
                                                         islands: qsTr("Chaque module flotte dans sa propre bulle, au centre."),
                                                         spread: qsTr("Les applications au centre ; les modules placés avant elles vont au bord gauche, ceux d'après au bord droit."),
                                                         stretched: qsTr("Une barre sur toute la largeur de l'écran, comme une barre des tâches.") })
                    readonly property var known: ["launcher", "apps", "media", "clock", "status", "downloads", "trash", "separator"]
                    readonly property bool legacy: win.on("dock/islands", true)
                    readonly property string layout: {
                        const s = String(win.pref("dock/layout", ""))
                        return ["compact", "islands", "spread", "stretched"].indexOf(s) >= 0 ? s : (legacy ? "spread" : "compact")
                    }
                    readonly property var list: {
                        let raw = win.pref("dock/modules", "")
                        if (raw === undefined || raw === null || raw === "") raw = legacy ? ["media", "apps", "trash"] : ["apps"]
                        else if (!Array.isArray(raw)) raw = String(raw).split(",")
                        const out = []
                        for (const k of raw) { const t = String(k).trim(); if (known.indexOf(t) >= 0 && out.indexOf(t) < 0) out.push(t) }
                        return out
                    }
                    property string selectedKey: ""
                    readonly property int selectedIndex: list.indexOf(selectedKey)
                    function save(l) { Preferences.setValue("dock/modules", l) }
                    function move(d) { const i = selectedIndex, j = i + d; if (i < 0 || j < 0 || j >= list.length) return; const l = list.slice(); l[i] = l[j]; l[j] = selectedKey; save(l) }
                    function remove() { if (selectedIndex < 0 || selectedKey === "apps") return; const l = list.slice(); l.splice(selectedIndex, 1); save(l); selectedKey = "" }
                    function add(k) { save(list.concat([k])); selectedKey = k }
                }
                SettingsRow {
                    title: qsTr("Disposition")
                    description: dockMods.layoutHelp[dockMods.layout]
                    SegmentedControl {
                        model: [qsTr("Compacte"), qsTr("Bulles"), qsTr("Aux bords"), qsTr("Barre")]
                        currentIndex: ["compact", "islands", "spread", "stretched"].indexOf(dockMods.layout)
                        onActivated: (i) => Preferences.setValue("dock/layout", ["compact", "islands", "spread", "stretched"][i])
                    }
                }

                Label { text: qsTr("Votre dock"); font.weight: Font.DemiBold; height: 40; verticalAlignment: Text.AlignBottom }
                Label { text: qsTr("Cliquez un module pour le déplacer ou le retirer. L'ordre va de gauche à droite."); level: Label.Secondary; font.pixelSize: Theme.fsSm; width: parent.width; wrapMode: Text.WordWrap }
                Item { width: 1; height: Theme.space3 }
                // Aperçu : le dock tel qu'il sera, en pastilles.
                Rectangle {
                    width: parent.width
                    height: dockPreview.height + Theme.space4 * 2
                    radius: Theme.radiusLg
                    color: Theme.surfaceSunken
                    Rectangle {
                        anchors { fill: parent; margins: Theme.space4 - Theme.space3 + 4 }
                        radius: Theme.radiusXl
                        color: Theme.surfaceWindow
                        border.width: 1; border.color: Theme.border
                    }
                    Flow {
                        id: dockPreview
                        anchors.centerIn: parent
                        width: parent.width - Theme.space4 * 2 - 8
                        spacing: Theme.space2
                        Repeater {
                            model: dockMods.list
                            delegate: Rectangle {
                                id: chip
                                required property string modelData
                                readonly property bool sel: dockMods.selectedKey === modelData
                                width: chipRow.implicitWidth + Theme.space3 * 2; height: 40
                                radius: Theme.radiusMd
                                color: sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20) : chipMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceGroup
                                border.width: sel ? 2 : 1
                                border.color: sel ? Theme.accentForeground : Theme.border
                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: Theme.space2
                                    Icon { name: dockMods.icons[chip.modelData]; width: 16; height: 16; color: chip.sel ? Theme.accentForeground : Theme.text; anchors.verticalCenter: parent.verticalCenter }
                                    Label { text: dockMods.names[chip.modelData]; font.pixelSize: Theme.fsSm; font.weight: chip.sel ? Font.DemiBold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: dockMods.selectedKey = chip.sel ? "" : chip.modelData }
                                Accessible.role: Accessible.Button
                                Accessible.name: dockMods.names[modelData]
                            }
                        }
                    }
                }
                Item { width: 1; height: Theme.space2 }
                // Module choisi : ce qu'il fait et ses actions.
                SettingsRow {
                    visible: dockMods.selectedIndex >= 0
                    title: dockMods.names[dockMods.selectedKey] || ""
                    description: dockMods.descriptions[dockMods.selectedKey] || ""
                    Row {
                        spacing: Theme.space2
                        Button { text: qsTr("Vers la gauche"); iconName: "chevron-l"; enabled: dockMods.selectedIndex > 0; onClicked: dockMods.move(-1) }
                        Button { text: qsTr("Vers la droite"); iconName: "chevron-r"; enabled: dockMods.selectedIndex < dockMods.list.length - 1; onClicked: dockMods.move(1) }
                        Button { text: qsTr("Retirer"); iconName: "close"; visible: dockMods.selectedKey !== "apps"; onClicked: dockMods.remove() }
                    }
                }

                Label { visible: addRep.count > 0; text: qsTr("Ajouter au dock"); font.weight: Font.DemiBold; height: 40; verticalAlignment: Text.AlignBottom }
                Item { width: 1; height: Theme.space2 }
                Flow {
                    width: parent.width
                    spacing: Theme.space2
                    Repeater {
                        id: addRep
                        model: dockMods.known.filter(k => dockMods.list.indexOf(k) < 0)
                        delegate: Button { required property string modelData; text: dockMods.names[modelData]; iconName: "plus"; onClicked: dockMods.add(modelData) }
                    }
                }

                Label { visible: dockMods.list.indexOf("clock") >= 0; text: qsTr("Horloge"); font.weight: Font.DemiBold; height: 40; verticalAlignment: Text.AlignBottom }
                Item { width: 1; height: Theme.space2 }
                SettingsRow {
                    visible: dockMods.list.indexOf("clock") >= 0
                    title: qsTr("Style")
                    SegmentedControl {
                        model: [qsTr("Heure"), qsTr("Heure et date"), qsTr("Analogique")]
                        currentIndex: Math.max(0, ["time", "date", "analog"].indexOf(String(win.pref("dock/clockStyle", "date"))))
                        onActivated: (i) => Preferences.setValue("dock/clockStyle", ["time", "date", "analog"][i])
                    }
                }
                SettingsRow {
                    visible: dockMods.list.indexOf("clock") >= 0
                    title: qsTr("Afficher les secondes")
                    Switch { checked: win.on("dock/clockSeconds", false); onToggled: (c) => Preferences.setValue("dock/clockSeconds", c) }
                }
                Item { width: 1; height: Theme.space4 }
                SettingsRow {
                    title: qsTr("Revenir au dock d'origine")
                    description: qsTr("Lecture en cours, applications et corbeille, aux bords de l'écran.")
                    Button { text: qsTr("Réinitialiser"); onClicked: { dockMods.selectedKey = ""; Preferences.setValue("dock/modules", ["media", "apps", "trash"]); Preferences.setValue("dock/layout", "spread"); Preferences.setValue("dock/clockStyle", "date"); Preferences.setValue("dock/clockSeconds", false) } }
                }
            }

            // Barre supérieure (page Bureau)
            Column {
                visible: win.page === "desktop"
                width: parent.width
                Label { text: qsTr("Barre supérieure"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 44; verticalAlignment: Text.AlignBottom }
                SettingsRow { title: qsTr("Afficher la date"); Switch { checked: win.on("topbar/showDate", true); onToggled: (c) => Preferences.setValue("topbar/showDate", c) } }
                SettingsRow {
                    title: qsTr("Pourcentage de batterie")
                    description: qsTr("Sinon, affiché seulement sous 20 %.")
                    Switch { checked: win.on("topbar/batteryPercent", false); onToggled: (c) => Preferences.setValue("topbar/batteryPercent", c) }
                }
            }

            // Notifications
            Column {
                visible: win.page === "notifications"
                width: parent.width
                SettingsRow {
                    title: qsTr("Ne pas déranger")
                    description: qsTr("Masque les bulles ; les notifications restent dans le calendrier.")
                    Switch { checked: win.on("notifications/dnd", false); onToggled: (c) => Preferences.setValue("notifications/dnd", c) }
                }
                // Concentration (ADR 0072) : lancée depuis le centre de contrôle, ou programmée ici.
                SettingsRow {
                    title: qsTr("Laisser passer appels et alarmes")
                    description: qsTr("Pendant Ne pas déranger ou la concentration, les bulles urgentes s'affichent quand même.")
                    Switch { checked: win.on("focus/allowUrgent", true); onToggled: (c) => Preferences.setValue("focus/allowUrgent", c) }
                }
                SettingsRow {
                    title: qsTr("Concentration programmée")
                    description: qsTr("Active la concentration chaque jour sur une plage horaire.")
                    Switch { objectName: "focusSchedule"; checked: win.on("focus/schedule", false); onToggled: (c) => Preferences.setValue("focus/schedule", c) }
                }
                SettingsRow {
                    visible: win.on("focus/schedule", false)
                    title: qsTr("Plage horaire")
                    SegmentedControl {
                        readonly property var ranges: [["09:00", "12:00"], ["14:00", "17:00"], ["09:00", "17:00"], ["20:00", "08:00"]]
                        model: [qsTr("9 h – 12 h"), qsTr("14 h – 17 h"), qsTr("9 h – 17 h"), qsTr("20 h – 8 h")]
                        currentIndex: Math.max(0, ranges.findIndex(r => r[0] === String(win.pref("focus/from", "09:00")) && r[1] === String(win.pref("focus/to", "12:00"))))
                        onActivated: (i) => { Preferences.setValue("focus/from", ranges[i][0]); Preferences.setValue("focus/to", ranges[i][1]) }
                    }
                }
            }

            // Écrans
            DisplaysPage { visible: win.page === "displays"; width: parent.width }

            // Énergie (powerdevil + power-profiles-daemon)
            Column {
                id: power
                visible: win.page === "power"
                width: parent.width
                property int prev: 0
                property string profile: ""
                onVisibleChanged: if (visible) { prev++; profile = Session.capture("powerprofilesctl", ["get"]).trim() }
                function duration(sec) {
                    const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60)
                    return h > 0 ? qsTr("%1 h %2").arg(h).arg(String(m).padStart(2, "0")) : qsTr("%1 min").arg(m)
                }
                function reload() { Session.launch("busctl", ["--user", "call", "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", "refreshStatus"]) }
                // Même réglage sur secteur et sur batterie, pour rester simple.
                function setIdle(group, enableKey, timeKey, minutes) {
                    for (const src of ["AC", "Battery", "LowBattery"]) {
                        win.kwrite("powerdevilrc", src + "/" + group, enableKey, minutes > 0 ? (enableKey === "AutoSuspendAction" ? 1 : "true") : (enableKey === "AutoSuspendAction" ? 0 : "false"))
                        if (minutes > 0) win.kwrite("powerdevilrc", src + "/" + group, timeKey, minutes * 60)
                    }
                    reload(); prev++
                }
                function idleIndex(group, enableKey, timeKey, values) {
                    prev
                    const on = win.kread("powerdevilrc", "AC/" + group, enableKey, enableKey === "AutoSuspendAction" ? 1 : "true")
                    if (on === "false" || on === "0") return values.length - 1
                    const m = Number(win.kread("powerdevilrc", "AC/" + group, timeKey, values[0] * 60)) / 60
                    const i = values.indexOf(m)
                    return i < 0 ? 0 : i
                }
                SettingsRow {
                    title: qsTr("Éteindre l'écran après")
                    SegmentedControl {
                        readonly property var values: [5, 10, 30, 0]
                        model: ["5 min", "10 min", "30 min", qsTr("Jamais")]
                        currentIndex: power.idleIndex("Display", "TurnOffDisplayWhenIdle", "TurnOffDisplayIdleTimeoutSec", values)
                        onActivated: (i) => power.setIdle("Display", "TurnOffDisplayWhenIdle", "TurnOffDisplayIdleTimeoutSec", values[i])
                    }
                }
                SettingsRow {
                    title: qsTr("Mettre en veille après")
                    SegmentedControl {
                        readonly property var values: [15, 30, 60, 0]
                        model: ["15 min", "30 min", "1 h", qsTr("Jamais")]
                        currentIndex: power.idleIndex("SuspendAndShutdown", "AutoSuspendAction", "AutoSuspendIdleTimeoutSec", values)
                        onActivated: (i) => power.setIdle("SuspendAndShutdown", "AutoSuspendAction", "AutoSuspendIdleTimeoutSec", values[i])
                    }
                }
                SettingsRow {
                    visible: power.profile !== ""
                    title: qsTr("Mode d'énergie")
                    description: qsTr("Économie : autonomie maximale. Performances : plus rapide, plus bruyant.")
                    SegmentedControl {
                        readonly property var values: ["power-saver", "balanced", "performance"]
                        model: [qsTr("Économie"), qsTr("Équilibré"), qsTr("Performances")]
                        currentIndex: Math.max(0, values.indexOf(power.profile))
                        onActivated: (i) => { Session.launch("powerprofilesctl", ["set", values[i]]); power.profile = values[i] }
                    }
                }
                SettingsRow {
                    visible: Battery.present
                    title: qsTr("Batterie")
                    description: Battery.timeRemaining > 0
                        ? (Battery.charging ? qsTr("Chargée dans %1") : qsTr("Environ %1 restantes")).arg(power.duration(Battery.timeRemaining)) : ""
                    Row {
                        spacing: Theme.space2
                        BatteryIcon { percentage: Battery.percentage; charging: Battery.charging; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: Battery.percentage + " %" + (Battery.charging ? qsTr(" · en charge") : ""); level: Label.Secondary }
                    }
                }
                SettingsRow {
                    visible: Battery.present && Battery.health >= 0
                    title: qsTr("Santé de la batterie")
                    description: qsTr("Capacité actuelle par rapport à une batterie neuve.")
                    Label {
                        text: Battery.health + " %"; font.weight: Font.DemiBold
                        color: Battery.health >= 80 ? Theme.accentText : Battery.health >= 60 ? Theme.warning : Theme.danger
                    }
                }
                SettingsRow {
                    id: limitRow
                    property int limit: Battery.chargeLimit
                    visible: Battery.present && limit > 0
                    title: qsTr("Limiter la charge à 80 %")
                    description: qsTr("Prolonge la durée de vie de la batterie si l'ordinateur reste souvent branché.")
                    Switch {
                        checked: limitRow.limit > 0 && limitRow.limit <= 80
                        // Mot de passe administrateur demandé : on relit l'état réel ensuite.
                        onToggled: (c) => {
                            Session.launch("pkexec", ["/usr/lib/vinx/vinx-admin", "charge-limit", c ? "80" : "100"])
                            limitRow.limit = c ? 80 : 100
                            recheck.restart()
                        }
                    }
                    Timer { id: recheck; interval: 20000; onTriggered: limitRow.limit = Battery.chargeLimit }
                }
                SettingsRow {
                    visible: Battery.present
                    title: qsTr("Fermer le couvercle")
                    SegmentedControl {
                        // powerdevil : 1 = veille, 32 = verrouiller l'écran, 0 = ne rien faire.
                        readonly property var values: [1, 32, 0]
                        model: [qsTr("Mettre en veille"), qsTr("Verrouiller"), qsTr("Ne rien faire")]
                        currentIndex: (power.prev, Math.max(0, values.indexOf(Number(win.kread("powerdevilrc", "AC/SuspendAndShutdown", "LidAction", 1)))))
                        onActivated: (i) => {
                            for (const src of ["AC", "Battery", "LowBattery"])
                                win.kwrite("powerdevilrc", src + "/SuspendAndShutdown", "LidAction", values[i])
                            power.reload(); power.prev++
                        }
                    }
                }
            }

            // Imprimantes
            PrintersPage { visible: win.page === "printers"; width: parent.width }

            // Applications par défaut (ADR 0059)
            DefaultAppsPage { visible: win.page === "defaultapps"; width: parent.width }
            AgendaPage { visible: win.page === "agenda"; width: parent.width }
            StoragePage { visible: win.page === "storage"; width: parent.width }

            // Bluetooth (ADR 0056)
            BluetoothPage { visible: win.page === "bluetooth"; width: parent.width }

            // Pilotes
            DriversPage { visible: win.page === "drivers"; width: parent.width }
            GamesPage { visible: win.page === "games"; width: parent.width }

            // Dépannage
            TroubleshootPage { visible: win.page === "troubleshoot"; width: parent.width; onOpenPage: (id) => win.page = id }

            // Utilisateurs
            UsersPage { visible: win.page === "users"; width: parent.width }

            // Sauvegarde : instantanés du système (Timeshift)
            Column {
                id: backup
                visible: win.page === "backup"
                width: parent.width
                // Sauvegarde des documents (ADR 0032) : vinx-backup, réglages dans le groupe [backup].
                property var st: ({ destination: "", connected: false, last: "", result: "", versions: [] })
                property var disks: []
                property bool choosing: false
                property string message: ""
                readonly property var folderKeys: [["DOCUMENTS", qsTr("Documents")], ["PICTURES", qsTr("Images")], ["DESKTOP", qsTr("Bureau")],
                                                   ["MUSIC", qsTr("Musique")], ["VIDEOS", qsTr("Vidéos")], ["DOWNLOAD", qsTr("Téléchargements")]]
                readonly property var folders: String(win.pref("backup/folders", "DOCUMENTS PICTURES DESKTOP")).split(/[ ;,]+/).filter(f => f)
                function load() {
                    try { st = JSON.parse(Session.capture("vinx-backup", ["status"]) || "{}") } catch (e) {}
                    try { disks = JSON.parse(Session.capture("vinx-backup", ["disks"]) || "[]") } catch (e) {}
                }
                function toggleFolder(key, on) {
                    const l = folders.filter(f => f !== key)
                    if (on) l.push(key)
                    Preferences.setValue("backup/folders", l.join(" "))
                }
                onVisibleChanged: if (visible) load()
                Component.onCompleted: if (visible) load()
                Timer { interval: 3000; repeat: true; running: backup.visible; onTriggered: backup.load() }

                Label { text: qsTr("Vos documents"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 36; verticalAlignment: Text.AlignBottom }
                SettingsRow {
                    title: backup.st.destination ? qsTr("Disque de sauvegarde : %1").arg(backup.st.destination.split("/").pop()) : qsTr("Disque de sauvegarde")
                    description: !backup.st.destination ? qsTr("Branchez une clé USB ou un disque externe, puis choisissez-le.")
                        : backup.st.connected ? qsTr("Branché.") : qsTr("Débranché : la sauvegarde reprendra dès qu'il sera branché.")
                    Button { text: backup.st.destination ? qsTr("Changer…") : qsTr("Choisir…"); variant: backup.st.destination ? Button.Ghost : Button.Primary
                             onClicked: { backup.choosing = !backup.choosing; backup.load() } }
                }
                Column {
                    visible: backup.choosing
                    width: parent.width
                    Label { visible: backup.disks.length === 0; width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; topPadding: Theme.space2; bottomPadding: Theme.space2
                            text: qsTr("Aucun disque externe détecté. Branchez-le, attendez quelques secondes, puis rouvrez cette liste.") }
                    Repeater {
                        model: backup.disks
                        SettingsRow {
                            required property var modelData
                            title: modelData.name
                            description: qsTr("%1 libres sur %2").arg(modelData.free).arg(modelData.size)
                            Button { text: qsTr("Utiliser ce disque"); variant: Button.Primary
                                     onClicked: { Preferences.setValue("backup/destination", modelData.path); backup.choosing = false; backup.load() } }
                        }
                    }
                }
                SettingsRow {
                    title: qsTr("Automatiquement")
                    description: qsTr("Une fois par jour, dès que le disque est branché. 30 versions sont gardées ; les fichiers inchangés ne prennent pas de place en plus.")
                    Switch { checked: win.on("backup/auto", true); onToggled: (c) => Preferences.setValue("backup/auto", c) }
                }
                Label { text: qsTr("Dossiers sauvegardés"); topPadding: Theme.space3 }
                Flow {
                    width: parent.width
                    spacing: Theme.space2
                    topPadding: Theme.space2
                    bottomPadding: Theme.space3
                    Repeater {
                        model: backup.folderKeys
                        Rectangle {
                            required property var modelData
                            readonly property bool on: backup.folders.indexOf(modelData[0]) >= 0
                            height: 30; radius: 15
                            width: chipLabel.implicitWidth + Theme.space4 * 2
                            color: on ? Theme.accent : Theme.surfaceSunken
                            border.width: on ? 0 : 1; border.color: Theme.border
                            Label { id: chipLabel; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: Theme.fsSm; color: parent.on ? Theme.accentText : Theme.text }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backup.toggleFolder(modelData[0], !parent.on) }
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: modelData[1]
                            Accessible.checked: on
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.border }
                SettingsRow {
                    title: backup.st.result === "running" ? qsTr("Sauvegarde en cours…")
                        : backup.st.last ? qsTr("Dernière sauvegarde : %1").arg(backup.st.last.replace(/^(\d+)-(\d+)-(\d+)/, "$3/$2/$1")) : qsTr("Aucune sauvegarde pour l'instant")
                    description: backup.st.result === "failed" ? qsTr("La dernière sauvegarde est incomplète : vérifiez la place libre sur le disque.") : ""
                    Button {
                        text: qsTr("Sauvegarder maintenant"); variant: Button.Secondary
                        enabled: backup.st.connected === true && backup.st.result !== "running" && backup.folders.length > 0
                        onClicked: { Session.launch("vinx-backup", ["run"]); backup.message = "" }
                    }
                }
                Label { visible: backup.st.connected === true && (backup.st.versions || []).length > 0; text: qsTr("Versions"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 48; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
                Repeater {
                    model: backup.st.connected === true ? (backup.st.versions || []).slice(0, 10) : []
                    SettingsRow {
                        required property string modelData
                        title: { const p = modelData.split("-"); return p[2] + "/" + p[1] + "/" + p[0] }
                        Button {
                            text: qsTr("Restaurer…"); variant: Button.Ghost
                            onClicked: {
                                const out = Session.capture("vinx-backup", ["restore", modelData]).trim()
                                backup.message = out ? qsTr("Fichiers copiés dans « %1 » : vos fichiers actuels n'ont pas été modifiés.").arg(out.split("/").pop())
                                                     : qsTr("La restauration a échoué.")
                                if (out) Session.launch("vinx-files", [out])
                            }
                        }
                    }
                }
                Label { visible: backup.message !== ""; text: backup.message; width: parent.width; wrapMode: Text.WordWrap; color: Theme.accentForeground; topPadding: Theme.space2 }

                Label { text: qsTr("Système"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 52; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
                SettingsRow {
                    title: qsTr("Instantanés du système")
                    description: qsTr("Programmes et réglages, pour revenir en arrière après une mise à jour.")
                    Button { text: qsTr("Ouvrir…"); variant: Button.Ghost; onClicked: Session.launch("vinx-updates", ["--page", "snapshots"]) }
                }
            }

            // Réseau
            Column {
                visible: win.page === "network"
                onVisibleChanged: if (visible) NetConfig.refresh()
                Component.onCompleted: if (visible) NetConfig.refresh()
                width: parent.width
                SettingsRow {
                    title: qsTr("État")
                    Label { text: !Network.available ? qsTr("Indisponible") : Network.connected ? qsTr("Connecté · %1").arg(Network.connectionName) : qsTr("Déconnecté"); level: Label.Secondary }
                }
                WifiNetworks { width: parent.width; listHeight: 340; visible: Wifi.available; topPadding: Theme.space2; bottomPadding: Theme.space3 }
                SettingsRow {
                    visible: Bluetooth.available
                    title: qsTr("Bluetooth")
                    Switch { checked: Bluetooth.powered; onToggled: (c) => Bluetooth.powered = c }
                }
                // VPN et adresse IP fixe (ADR 0030), sans le module réseau de KDE.
                Item {
                    width: parent.width; height: 48
                    Label { text: qsTr("VPN"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; anchors.bottom: parent.bottom; anchors.bottomMargin: 4 }
                    Button { anchors { right: parent.right; bottom: parent.bottom } text: qsTr("Importer…"); variant: Button.Ghost; onClicked: vpnDialog.open() }
                }
                Label {
                    visible: NetConfig.vpns.length === 0
                    width: parent.width; wrapMode: Text.WordWrap; level: Label.Secondary; font.pixelSize: Theme.fsSm
                    text: qsTr("Aucun VPN. Importez le fichier fourni par votre entreprise ou votre fournisseur (WireGuard .conf, OpenVPN .ovpn).")
                }
                Repeater {
                    model: NetConfig.vpns
                    SettingsRow {
                        required property var modelData
                        title: modelData.name
                        description: modelData.kind + (modelData.active ? qsTr(" · connecté") : "")
                        Row {
                            spacing: Theme.space2
                            Button { text: qsTr("Supprimer"); variant: Button.Ghost; onClicked: NetConfig.removeVpn(modelData.name) }
                            Switch { checked: modelData.active; onToggled: (c) => NetConfig.setVpnActive(modelData.name, c) }
                        }
                    }
                }
                Label { visible: netMessage.text !== ""; id: netMessage; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.fsSm; topPadding: Theme.space2
                        property bool ok: true; color: ok ? Theme.accentForeground : Theme.danger }
                Connections { target: NetConfig; function onFinished(ok, msg) { netMessage.ok = ok; netMessage.text = msg } }
                FileDialog {
                    id: vpnDialog
                    title: qsTr("Importer un VPN")
                    nameFilters: [qsTr("Fichiers VPN (*.conf *.ovpn)")]
                    onAccepted: NetConfig.importVpn(String(selectedFile))
                }

                Label { text: qsTr("Adresse IP"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 48; verticalAlignment: Text.AlignBottom; bottomPadding: 4; visible: NetConfig.activeConnection !== "" }
                SettingsRow {
                    visible: NetConfig.activeConnection !== ""
                    title: qsTr("Adresse de « %1 »").arg(NetConfig.activeConnection)
                    description: qsTr("Automatique dans presque tous les cas. Une adresse fixe sert à un serveur ou à une imprimante partagée.")
                    SegmentedControl {
                        model: [qsTr("Automatique"), qsTr("Fixe")]
                        currentIndex: ipForm.manual ? 1 : 0
                        onActivated: (i) => { if (i === 0) { ipForm.manual = false; NetConfig.setAutomaticIp() } else ipForm.manual = true }
                    }
                }
                Column {
                    id: ipForm
                    property bool manual: NetConfig.ipv4.manual === true
                    visible: manual && NetConfig.activeConnection !== ""
                    width: parent.width
                    spacing: Theme.space2
                    Repeater {
                        id: ipFields
                        model: [{ key: "address", label: qsTr("Adresse"), hint: "192.168.1.50" },
                                { key: "prefix", label: qsTr("Masque (longueur)"), hint: "24" },
                                { key: "gateway", label: qsTr("Passerelle"), hint: "192.168.1.1" },
                                { key: "dns", label: qsTr("Serveur DNS"), hint: "1.1.1.1" }]
                        SettingsRow {
                            required property var modelData
                            property alias value: field.text
                            title: modelData.label
                            Rectangle {
                                width: 200; height: 32; radius: Theme.radiusSm
                                color: Theme.surfaceSunken
                                border.width: field.activeFocus ? 2 : 1
                                border.color: field.activeFocus ? Theme.accentForeground : Theme.border
                                TextInput {
                                    id: field
                                    anchors { fill: parent; leftMargin: Theme.space2; rightMargin: Theme.space2 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: NetConfig.ipv4[modelData.key] !== undefined ? String(NetConfig.ipv4[modelData.key]) : ""
                                    color: Theme.text; font.pixelSize: Theme.fsMd; selectByMouse: true
                                    Label { visible: !field.text; text: modelData.hint; level: Label.Tertiary; anchors.verticalCenter: parent.verticalCenter }
                                }
                            }
                        }
                    }
                    Button {
                        anchors.right: parent.right
                        text: qsTr("Enregistrer l'adresse")
                        variant: Button.Primary
                        onClicked: NetConfig.setManualIp(ipFields.itemAt(0).value, parseInt(ipFields.itemAt(1).value) || 24,
                                                         ipFields.itemAt(2).value, ipFields.itemAt(3).value)
                    }
                }
                SettingsRow {
                    title: qsTr("Réseaux d'entreprise (802.1X), proxy et cas particuliers")
                    description: qsTr("Réglages experts.")
                    Button { text: qsTr("Avancé…"); variant: Button.Ghost; onClicked: Session.launch("systemsettings", ["kcm_networkmanagement"]) }
                }
            }

            // Son
            Column {
                visible: win.page === "sound"
                width: parent.width
                onVisibleChanged: if (visible) Audio.refreshSinks()
                SettingsRow {
                    title: qsTr("Volume")
                    description: Audio.available ? qsTr("%1 %").arg(Math.round(Audio.volume * 100)) : qsTr("Indisponible")
                    Slider { width: 220; enabled: Audio.available; value: Audio.volume; onMoved: (v) => Audio.volume = v }
                }
                SettingsRow {
                    title: qsTr("Couper le son")
                    Switch { checked: Audio.muted; enabled: Audio.available; onToggled: (c) => Audio.muted = c }
                }
                // Sons système VinX (ADR 0078).
                SettingsRow {
                    title: qsTr("Sons du système")
                    description: qsTr("Ouverture de session, notifications, capture d'écran et branchement du chargeur. Muets en mode Concentration, Jeu et Ne pas déranger.")
                    Switch { checked: win.on("sound/system", true); onToggled: (c) => Preferences.setValue("sound/system", c) }
                }
                Label { visible: Audio.sinks.length > 0; text: qsTr("Sortie"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 44; verticalAlignment: Text.AlignBottom }
                Repeater {
                    model: Audio.sinks
                    delegate: SettingsRow {
                        required property var modelData
                        title: modelData.name
                        Button {
                            text: modelData.isDefault ? qsTr("Utilisée") : qsTr("Utiliser")
                            variant: modelData.isDefault ? Button.Ghost : Button.Secondary
                            enabled: !modelData.isDefault
                            onClicked: Audio.setDefaultSink(modelData.id)
                        }
                    }
                }
            }

            // Date et heure (timedatectl ; les modifications passent par polkit)
            Column {
                id: dt
                visible: win.page === "datetime"
                width: parent.width
                property var info: ({})
                property var zones: []
                function load() {
                    const o = {}
                    Session.capture("timedatectl", ["show"]).split("\n").forEach(l => { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1) })
                    info = o
                    if (!zones.length) zones = Session.capture("timedatectl", ["list-timezones"]).split("\n").filter(z => z.indexOf("/") > 0)
                }
                onVisibleChanged: if (visible) load()
                Timer { id: dtReload; interval: 1500; onTriggered: dt.load() }
                SettingsRow {
                    title: qsTr("Réglage automatique")
                    description: qsTr("Synchronise l'heure par Internet (NTP).")
                    Switch {
                        checked: dt.info.NTP === "yes"
                        onToggled: (c) => { Session.launch("timedatectl", ["set-ntp", c ? "true" : "false"]); dtReload.restart() }
                    }
                }
                SettingsRow {
                    title: qsTr("Fuseau horaire")
                    description: dt.info.Timezone || qsTr("Inconnu")
                    Button { text: zonePicker.visible ? qsTr("Fermer") : qsTr("Changer…"); variant: Button.Secondary; onClicked: zonePicker.visible = !zonePicker.visible }
                }
                Column {
                    id: zonePicker
                    visible: false
                    width: parent.width
                    spacing: Theme.space2
                    Rectangle {
                        width: parent.width; height: 32; radius: Theme.radiusSm
                        color: Theme.surfaceSunken; border.width: 1; border.color: Theme.border
                        TextInput {
                            id: zoneFilter
                            anchors { fill: parent; leftMargin: Theme.space3; rightMargin: Theme.space3 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; font.pixelSize: Theme.fsMd
                            Label { visible: !zoneFilter.text; text: qsTr("Filtrer (ex. Paris)"); level: Label.Tertiary; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                    ListView {
                        width: parent.width; height: 220; clip: true
                        model: dt.zones.filter(z => z.toLowerCase().indexOf(zoneFilter.text.toLowerCase()) >= 0)
                        delegate: MenuItem {
                            required property var modelData
                            width: ListView.view.width
                            text: modelData.replace(/_/g, " ")
                            checked: modelData === dt.info.Timezone
                            onTriggered: { Session.launch("timedatectl", ["set-timezone", modelData]); zonePicker.visible = false; dtReload.restart() }
                        }
                    }
                }
                SettingsRow {
                    title: qsTr("Format 24 heures")
                    Switch { checked: win.on("clock/24h", true); onToggled: (c) => Preferences.setValue("clock/24h", c) }
                }
            }

            // Mises à jour
            Column {
                visible: win.page === "updates"
                width: parent.width
                SettingsRow {
                    title: qsTr("Vérifier automatiquement")
                    description: qsTr("Toutes les 6 heures ; une notification signale les mises à jour disponibles.")
                    Switch { checked: win.on("updates/autoCheck", true); onToggled: (c) => Preferences.setValue("updates/autoCheck", c) }
                }
                SettingsRow {
                    title: qsTr("Mettre à jour les applications automatiquement")
                    description: qsTr("Les applications Flathub se mettent à jour en arrière-plan, sans mot de passe. Le système reste à votre initiative.")
                    Switch { checked: win.on("updates/autoApps", false); onToggled: (c) => Preferences.setValue("updates/autoApps", c) }
                }
                SettingsRow {
                    title: qsTr("Installer les mises à jour")
                    description: qsTr("Version de VinX OS, système Debian, bureau VinX et applications, avec l'historique.")
                    Button { text: qsTr("Ouvrir…"); variant: Button.Secondary; onClicked: Session.launch("vinx-updates") }
                }
            }

            // Accessibilité
            Column {
                visible: win.page === "accessibility"
                width: parent.width
                // Accessibilité (ADR 0033) : vue, lecture, mouvement.
                function kw(file, group, key, value) { Session.run("kwriteconfig6", ["--file", file, "--group", group, "--key", key, String(value)]) }
                Label { text: qsTr("Voir"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 36; verticalAlignment: Text.AlignBottom }
                SettingsRow {
                    title: qsTr("Taille du texte")
                    SegmentedControl {
                        readonly property var scales: [1.0, 1.15, 1.3]
                        model: [qsTr("Normale"), qsTr("Grande"), qsTr("Très grande")]
                        currentIndex: Math.max(0, scales.indexOf(Number(win.pref("accessibility/textScale", 1.0))))
                        onActivated: (i) => Preferences.setValue("accessibility/textScale", scales[i])
                    }
                }
                SettingsRow {
                    title: qsTr("Contraste élevé")
                    description: qsTr("Textes et bordures plus marqués, fonds unis.")
                    Switch { checked: win.on("accessibility/highContrast", false); onToggled: (c) => Preferences.setValue("accessibility/highContrast", c) }
                }
                SettingsRow {
                    title: qsTr("Loupe")
                    description: qsTr("Méta + = pour agrandir, Méta + − pour réduire, autour du pointeur.")
                    Switch {
                        checked: win.on("accessibility/magnifier", false)
                        onToggled: (c) => {
                            Preferences.setValue("accessibility/magnifier", c)
                            parent.parent.parent.kw("kwinrc", "Plugins", "zoomEnabled", c)
                            Session.callDBus("org.kde.KWin", "/Effects", "org.kde.kwin.Effects", c ? "loadEffect" : "unloadEffect", ["zoom"])
                        }
                    }
                }
                SettingsRow {
                    title: qsTr("Taille du pointeur")
                    description: qsTr("Pris en compte à la prochaine ouverture de session.")
                    SegmentedControl {
                        readonly property var sizes: [24, 36, 48]
                        model: [qsTr("Normale"), qsTr("Grande"), qsTr("Très grande")]
                        currentIndex: Math.max(0, sizes.indexOf(Number(win.pref("accessibility/cursorSize", 24))))
                        onActivated: (i) => {
                            Preferences.setValue("accessibility/cursorSize", sizes[i])
                            parent.parent.parent.kw("kcminputrc", "Mouse", "cursorSize", sizes[i])
                        }
                    }
                }
                Label { text: qsTr("Entendre"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 52; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
                SettingsRow {
                    id: orcaRow
                    readonly property bool installed: Session.fileExists("/usr/bin/orca")
                    title: qsTr("Lecteur d'écran")
                    description: installed ? qsTr("Lit à voix haute ce qui est à l'écran (Orca). Démarre aussi à chaque ouverture de session.")
                                           : qsTr("Le lecteur d'écran Orca n'est pas installé.")
                    Row {  // le bouton masqué ne doit pas décaler l'interrupteur
                        Switch {
                            visible: orcaRow.installed
                            checked: win.on("accessibility/screenReader", false)
                            onToggled: (c) => {
                                Preferences.setValue("accessibility/screenReader", c)
                                if (c) {
                                    Session.run("sh", ["-c", "mkdir -p \"$HOME/.config/autostart\" && printf '[Desktop Entry]\\nType=Application\\nName=Orca\\nExec=orca --replace\\nNoDisplay=true\\n' > \"$HOME/.config/autostart/orca.desktop\""])
                                    Session.launch("orca", ["--replace"])
                                } else {
                                    Session.run("sh", ["-c", "rm -f \"$HOME/.config/autostart/orca.desktop\"; pkill -x orca || true"])
                                }
                            }
                        }
                        Button {
                            visible: !orcaRow.installed
                            text: qsTr("Installer"); variant: Button.Primary; enabled: !DebianPackages.busy
                            onClicked: DebianPackages.install("orca", qsTr("Lecteur d'écran"))
                        }
                    }
                }
                Label { text: qsTr("Bouger"); font.pixelSize: Theme.fsHeading; font.weight: Font.DemiBold; height: 52; verticalAlignment: Text.AlignBottom; bottomPadding: 4 }
                SettingsRow {
                    title: qsTr("Réduire les animations")
                    description: qsTr("Ouvre panneaux et menus sans transition.")
                    Switch { checked: win.on("accessibility/reduceMotion", false); onToggled: (c) => Preferences.setValue("accessibility/reduceMotion", c) }
                }
            }

            // Clavier : raccourcis modifiables (ADR 0060).
            ShortcutsPage { visible: win.page === "keyboard"; width: parent.width }

            // À propos
            Column {
                visible: win.page === "about"
                width: parent.width
                spacing: Theme.space4
                Row {
                    spacing: Theme.space4
                    Icon { name: "vinx"; width: 64; height: 46; color: Theme.logo; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Label { text: Session.osName; font.pixelSize: Theme.fsLg; font.weight: Font.DemiBold }
                        Label { text: qsTr("Simple. Ergonomique. Stable."); level: Label.Secondary }
                    }
                }
                Column {
                    width: parent.width
                    SettingsRow { title: qsTr("Nom de l'ordinateur"); Label { text: Session.hostName(); level: Label.Secondary } }
                    SettingsRow { title: qsTr("Utilisateur"); Label { text: Session.userName; level: Label.Secondary } }
                    SettingsRow { title: qsTr("Noyau Linux"); Label { text: Session.kernelVersion(); level: Label.Secondary } }
                    SettingsRow {
                        title: qsTr("Version de VinX OS")
                        description: qsTr("Versions détaillées et mises à jour.")
                        Button { text: qsTr("Mises à jour…"); onClicked: Session.launch("vinx-updates") }
                    }
                }
            }
        }
    }
    WindowChrome { id: chrome; roundContent: String(Preferences.value("windows/roundedCorners", true)) !== "false"; visible: parent.Window.window ? parent.Window.window.integratedTitle : true }
}
