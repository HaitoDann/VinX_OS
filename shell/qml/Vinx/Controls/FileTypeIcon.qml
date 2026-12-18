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
        txt: "text", log: "text", csv: "calc", ini: "text", conf: "text",
        // Code : une icône par langage (ADR 0079), « code » pour les autres.
        sh: "code-shell", bash: "code-shell", zsh: "code-shell", vxs: "code-shell", py: "code-python", pyw: "code-python",
        js: "code-javascript", mjs: "code-javascript", cjs: "code-javascript", jsx: "code-javascript",
        ts: "code-typescript", tsx: "code-typescript", json: "code-json", html: "code-html", htm: "code-html",
        css: "code-css", scss: "code-css", c: "code-c", h: "code-c", cpp: "code-cpp", cc: "code-cpp", cxx: "code-cpp",
        hpp: "code-cpp", hh: "code-cpp", rs: "code-rust", go: "code-go", java: "code-java", qml: "code-qml",
        php: "code-php", sql: "code-sql", md: "code-markdown", markdown: "code-markdown",
        xml: "code", rb: "code", yaml: "code", yml: "code", toml: "code",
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
        if (/x-shellscript/.test(m)) return "code-shell"
        if (/x-python/.test(m)) return "code-python"
        if (/typescript/.test(m)) return "code-typescript"
        if (/javascript/.test(m)) return "code-javascript"
        if (/x-c\+\+/.test(m)) return "code-cpp"
        if (/x-csrc|x-chdr/.test(m)) return "code-c"
        if (/x-rust/.test(m)) return "code-rust"
        if (/x-go/.test(m)) return "code-go"
        if (/x-java/.test(m)) return "code-java"
        if (/x-qml/.test(m)) return "code-qml"
        if (/\/json/.test(m)) return "code-json"
        if (/text\/html/.test(m)) return "code-html"
        if (/text\/css/.test(m)) return "code-css"
        if (/markdown/.test(m)) return "code-markdown"
        if (/x-php/.test(m)) return "code-php"
        if (/sql/.test(m)) return "code-sql"
        if (/\/xml|x-yaml|toml/.test(m)) return "code"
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
        // L'extension d'un langage connu l'emporte (.ts est aussi un type vidéo, .rs mal reconnu).
        const byName = forName(name, false)
        if (byName.indexOf("code-") === 0) return byName
        return forMime(mime) || byName
    }

    width: size; height: size
    // Éléments cachés (.config, .cache…) atténués (ADR 0078).
    opacity: String(fileName || "").startsWith(".") ? 0.45 : 1
    source: "qrc:/qt/qml/Vinx/Controls/filetypes/" + root.kind + ".svg"
    sourceSize: Qt.size(size * 2, size * 2)
    smooth: true
}
