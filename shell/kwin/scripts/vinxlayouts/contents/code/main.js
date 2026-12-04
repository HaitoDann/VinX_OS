// Dispositions de fenêtres VinX (ADR 0072) : place la fenêtre active sur une fraction de l'écran.
// Appelé par les pastilles des applications VinX (kglobalaccel invokeShortcut « VinX Layout <id> »),
// par des raccourcis et par le menu clic droit de la barre de titre (toutes les fenêtres).
const layouts = [
    { id: "left-half",   text: "Moitié gauche",        fr: [0, 0, 1 / 2, 1], keys: "" },
    { id: "right-half",  text: "Moitié droite",        fr: [1 / 2, 0, 1 / 2, 1], keys: "" },
    { id: "left-two",    text: "Deux tiers à gauche",  fr: [0, 0, 2 / 3, 1], keys: "Meta+Alt+Left" },
    { id: "right-one",   text: "Un tiers à droite",    fr: [2 / 3, 0, 1 / 3, 1], keys: "" },
    { id: "left-one",    text: "Un tiers à gauche",    fr: [0, 0, 1 / 3, 1], keys: "" },
    { id: "right-two",   text: "Deux tiers à droite",  fr: [1 / 3, 0, 2 / 3, 1], keys: "Meta+Alt+Right" },
    { id: "center-one",  text: "Tiers du milieu",      fr: [1 / 3, 0, 1 / 3, 1], keys: "" },
    { id: "top-left",    text: "Quart haut gauche",    fr: [0, 0, 1 / 2, 1 / 2], keys: "" },
    { id: "top-right",   text: "Quart haut droit",     fr: [1 / 2, 0, 1 / 2, 1 / 2], keys: "" },
    { id: "bottom-left", text: "Quart bas gauche",     fr: [0, 1 / 2, 1 / 2, 1 / 2], keys: "" },
    { id: "bottom-right", text: "Quart bas droit",     fr: [1 / 2, 1 / 2, 1 / 2, 1 / 2], keys: "" },
    { id: "center",      text: "Centrer",              fr: [1 / 6, 1 / 10, 2 / 3, 4 / 5], keys: "Meta+Alt+C" },
    { id: "full",        text: "Plein écran",          fr: [0, 0, 1, 1], keys: "" }
];

const GAP = 0;

function place(win, l) {
    if (!win || !win.normalWindow || !win.resizeable) return;
    if (l.id === "full") { win.setMaximize(true, true); return; }
    if (win.maximizable) win.setMaximize(false, false);
    const a = workspace.clientArea(KWin.MaximizeArea, win);
    const f = l.fr;
    win.frameGeometry = {
        x: Math.round(a.x + a.width * f[0]) + GAP,
        y: Math.round(a.y + a.height * f[1]) + GAP,
        width: Math.round(a.width * f[2]) - 2 * GAP,
        height: Math.round(a.height * f[3]) - 2 * GAP
    };
}

for (const l of layouts)
    registerShortcut("VinX Layout " + l.id, "VinX : " + l.text, l.keys, function () { place(workspace.activeWindow, l); });

registerUserActionsMenu(function (win) {
    if (!win.normalWindow || !win.resizeable) return null;
    return {
        text: "Disposition",
        items: layouts.map(function (l) {
            return { text: l.text, checkable: false, triggered: function () { place(win, l); } };
        })
    };
});
