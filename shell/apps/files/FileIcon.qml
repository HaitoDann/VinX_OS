import QtQuick
import Vinx.Theme
import Vinx.Controls

// Icône d'un élément : miniature pour les images locales, sinon icône VinX du type de fichier
// (style « Plat VinX », ADR 0055).
Item {
    id: root
    property string iconName
    property url url
    property bool isDir
    property bool isImage
    property string name
    property string mimeType
    property real size: 48

    width: size; height: size
    Image {
        id: thumb
        anchors.fill: parent
        visible: root.isImage && status === Image.Ready
        source: root.isImage ? root.url : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
    }
    FileTypeIcon {
        anchors.fill: parent
        visible: !thumb.visible
        size: root.size
        fileName: root.name
        isDir: root.isDir
        mimeType: root.mimeType
    }
}
