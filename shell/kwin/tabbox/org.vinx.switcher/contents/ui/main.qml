import QtQuick
import QtQuick.Window
import org.kde.kwin as KWin
import Vinx.Theme
import Vinx.System

// Alt+Tab VinX (ADR 0061), chargé par KWin ([TabBox] LayoutName=org.vinx.switcher).
KWin.TabBoxSwitcher {
    id: tabBox
    currentIndex: view.currentIndex

    // Apparence : préférences VinX (clair/sombre, accent résolu par le bureau).
    function applyTheme() {
        Preferences.reload()
        const dark = Preferences.value("appearance/dark", false)
        Theme.dark = dark === true || dark === "true"
        const accent = String(Preferences.value("appearance/resolvedAccent", ""))
        if (Theme.accents.some(a => a.id === accent)) Theme.accentId = accent
        const rm = Preferences.value("accessibility/reduceMotion", false)
        Theme.reduceMotion = rm === true || rm === "true"
    }
    onVisibleChanged: if (visible) applyTheme()

    Window {
        id: dialog
        visible: tabBox.visible
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        color: "transparent"
        width: view.implicitWidth
        height: view.implicitHeight
        x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - width) / 2
        y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - height) / 2

        SwitcherView {
            id: view
            anchors.fill: parent
            maxWidth: tabBox.screenGeometry.width * 0.9
            model: tabBox.model
            thumbnail: Component {
                KWin.WindowThumbnail { wId: parent ? parent.windowId : undefined }
            }
            onActivated: (i) => { tabBox.currentIndex = i; tabBox.model.activate(i) }
        }
    }
    Connections {
        target: tabBox
        function onCurrentIndexChanged() { view.currentIndex = tabBox.currentIndex }
    }
}
