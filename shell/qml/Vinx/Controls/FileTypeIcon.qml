import QtQuick
import Vinx.Controls

// Icône d'un dossier ou d'un type de fichier, format « bandeau » (ADR 0066) :
// branding/filetypes/*.svg (gen_filetypes.py).
Image {
    id: root
    property string fileName
    property bool isDir: false
    property string mimeType
    property string kind: typeOf(fileName, isDir, mimeType)
    property real size: 48
    // Type d'icône : « folder », « text », « writer », « calc », « impress », « pdf », « image »,
    // « archive », « audio », « video », « code », « deb » ou « other » ; d'après le type MIME, sinon l'extension.
    readonly property var byExt: ({
        txt: "text", md: "text", log: "text", csv: "calc", ini: "text", conf: "text",
        sh: "code", py: "code", js: "code", ts: "code", json: "code", xml: "code", html: "code", css: "code", c: "code", h: "code",
        cpp: "code", hpp: "code", rs: "code", go: "code", java: "code", qml: "code", rb: "code", php: "code", sql: "code", yaml: "code", yml: "code", toml: "code",
        deb: "deb",
        odt: "writer", ott: "writer", doc: "writer", docx: "writer", rtf: "writer",
        ods: "calc", ots: "calc", xls: "calc", xlsx: "calc",
        odp: "impress", otp: "impress", ppt: "impress", pptx: "impress",
        pdf: "pdf",
        png: "image", jpg: "image", jpeg: "image", gif: "image", webp: "image", bmp: "image", svg: "image", heic: "image", avif: "image", tif: "image", tiff: "image",
        zip: "archive", tar: "archive", gz: "archive", tgz: "archive", xz: "archive", bz2: "archive", zst: "archive", "7z": "archive", rar: "archive",
        mp3: "audio", ogg: "audio", flac: "audio", wav: "audio", m4a: "audio", opus: "audio",
        mp4: "video", mkv: "video", webm: "video", avi: "video", mov: "video"
    })

    function forMime(mime) {
        const m = String(mime || "")
        if (m === "inode/directory") return "folder"
        if (m === "application/pdf") return "pdf"
        if (m === "application/vnd.debian.binary-package" || m === "application/x-deb") return "deb"
        if (/x-shellscript|x-python|javascript|typescript|x-csrc|x-chdr|x-c\+\+|x-rust|x-go|x-java|x-qml|\/json|\/xml|text\/html|text\/css|x-yaml|toml|sql/.test(m)) return "code"
        if (/opendocument\.text|wordprocessingml|msword|rtf/.test(m)) return "writer"
        if (/opendocument\.spreadsheet|spreadsheetml|ms-excel|text\/csv/.test(m)) return "calc"
        if (/opendocument\.presentation|presentationml|ms-powerpoint/.test(m)) return "impress"
        if (/^image\//.test(m)) return "image"
        if (/^audio\//.test(m)) return "audio"
        if (/^video\//.test(m)) return "video"
        if (/zip|tar|compressed|x-7z|rar|x-xz|bzip|gzip|zstd/.test(m)) return "archive"
        if (/^text\//.test(m)) return "text"
        return ""
    }

    function forName(name, isDir) {
        if (isDir) return "folder"
        const n = String(name || "").toLowerCase()
        if (/\.tar\.(gz|xz|bz2|zst)$/.test(n)) return "archive"
        const dot = n.lastIndexOf(".")
        return dot > 0 ? (byExt[n.slice(dot + 1)] || "other") : "other"
    }

    // Dossiers personnels (ADR 0070) : une couleur et un repère par dossier, d'après le nom
    // (noms XDG français et anglais).
    readonly property var folderByName: ({
        "documents": "folder-documents", "bureau": "folder-desktop", "desktop": "folder-desktop",
        "images": "folder-images", "pictures": "folder-images",
        "musique": "folder-music", "music": "folder-music",
        "téléchargements": "folder-downloads", "downloads": "folder-downloads",
        "vidéos": "folder-videos", "videos": "folder-videos"
    })
    function typeOf(name, isDir, mime) {
        if (isDir) return folderByName[String(name || "").toLowerCase()] || "folder"
        return forMime(mime) || forName(name, false)
    }

    width: size; height: size
    // Éléments cachés (.config, .cache…) atténués (ADR 0078).
    opacity: String(fileName || "").startsWith(".") ? 0.45 : 1
    source: "qrc:/qt/qml/Vinx/Controls/filetypes/" + root.kind + ".svg"
    sourceSize: Qt.size(size * 2, size * 2)
    smooth: true
}
