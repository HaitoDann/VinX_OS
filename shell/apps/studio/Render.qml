import QtQuick
import Vinx.Theme
import Vinx.System
import Vinx.Shell

// vinx-studio --render : le document seul, sans l'éditeur. Son code n'est pas exécuté.
Window {
    property string startText: ""
    property string error: project.error ? project.error.line + ": " + project.error.message : stage.buildError
    width: 780; height: stage.widget ? 520 : 700
    visible: true
    color: Theme.background
    AppearanceSync {}
    Project { id: project }
    Stage { id: stage; anchors.fill: parent; project: project; editing: false }
    Component.onCompleted: project.load(startText, true)
}
