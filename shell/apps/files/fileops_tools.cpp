// Outils du quotidien de Fichiers (ADR 0067) : PDF, réduction d'images, renommage par lot, e-mail.
#include "fileops.h"
#include "fileops_tools.h"
#include "folderentry.h"

#include <QDir>
#include <QFile>
#include <QImageReader>
#include <QImageWriter>
#include <QLocale>
#include <QPainter>
#include <QPdfWriter>
#include <QProcess>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <memory>

bool FileOps::isOfficeDocument(const QString &name) { return filetools::isOfficeDocument(name); }
bool FileOps::isImage(const QString &name) { return filetools::isImage(name); }
QString FileOps::formatSize(qint64 bytes) { return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeTraditionalFormat); }

qint64 FileOps::totalSize(const QList<QUrl> &urls) const
{
    qint64 t = 0;
    for (const QUrl &u : urls)
        if (u.isLocalFile())
            t += QFileInfo(u.toLocalFile()).size();
    return t;
}

namespace {
QImage readImage(const QString &path, QSize maxSize = {})
{
    QImageReader r(path);
    r.setAutoTransform(true);   // photos de téléphone : orientation EXIF
    if (maxSize.isValid() && r.size().isValid())
        r.setScaledSize(filetools::reducedSize(r.size(), qMax(maxSize.width(), maxSize.height())));
    return r.read();
}
} // namespace

void FileOps::convertToPdf(const QList<QUrl> &urls)
{
    QStringList docs, images;
    for (const QUrl &u : urls) {
        if (!u.isLocalFile())
            continue;
        const QString p = u.toLocalFile();
        if (filetools::isImage(p))
            images << p;
        else if (filetools::isOfficeDocument(p))
            docs << p;
    }
    if (docs.isEmpty() && images.isEmpty())
        return;
    const QString dir = QFileInfo(docs.isEmpty() ? images.first() : docs.first()).absolutePath();
    const QString soffice = QStandardPaths::findExecutable(QStringLiteral("soffice")).isEmpty()
        ? QStandardPaths::findExecutable(QStringLiteral("libreoffice")) : QStandardPaths::findExecutable(QStringLiteral("soffice"));
    if (!docs.isEmpty() && soffice.isEmpty()) {
        Q_EMIT failed(tr("LibreOffice est nécessaire pour convertir les documents en PDF."));
        return;
    }
    begin(tr("Conversion en PDF"));
    const QString photosName = tr("Photos");
    runInThread([this, docs, images, dir, soffice, photosName](const std::function<void(int)> &report) -> QString {
        QStringList made;
        const QDir d(dir);
        const auto exists = [&d](const QString &n) { return d.exists(n); };
        const int total = int(docs.size() + images.size());
        int done = 0;
        if (!docs.isEmpty()) {
            // Profil LibreOffice séparé : la conversion marche même si LibreOffice est déjà ouvert.
            QTemporaryDir tmp;
            QProcess p;
            p.start(soffice, QStringList{QStringLiteral("-env:UserInstallation=file://") + QDir::tempPath() + QStringLiteral("/vinx-pdf-profile"),
                QStringLiteral("--headless"), QStringLiteral("--convert-to"), QStringLiteral("pdf"), QStringLiteral("--outdir"), tmp.path()} + docs);
            if (!p.waitForFinished(300000) || p.exitCode() != 0)
                return tr("La conversion en PDF a échoué.");
            for (const QString &doc : docs) {
                const QString out = QFileInfo(doc).completeBaseName() + QStringLiteral(".pdf");
                if (!QFile::exists(tmp.filePath(out)))
                    continue;
                const QString name = uniqueName(out, exists);
                if (QFile::copy(tmp.filePath(out), d.filePath(name)))
                    made << name;
                report(++done * 100 / total);
            }
            if (made.isEmpty())
                return tr("La conversion en PDF a échoué.");
        }
        if (!images.isEmpty()) {
            // Un seul PDF, une page A4 par photo, orientée comme la photo.
            const QString base = images.size() == 1 ? QFileInfo(images.first()).completeBaseName() : photosName;
            const QString name = uniqueName(base + QStringLiteral(".pdf"), exists);
            QPdfWriter pdf(d.filePath(name));
            pdf.setResolution(150);
            pdf.setPageSize(QPageSize(QPageSize::A4));
            pdf.setPageMargins(QMarginsF(10, 10, 10, 10), QPageLayout::Millimeter);
            pdf.setCreator(QStringLiteral("VinX Fichiers"));
            QPainter painter;
            bool first = true;
            for (const QString &img : images) {
                const QImage im = readImage(img, QSize(2400, 2400));
                if (im.isNull())
                    continue;
                pdf.setPageOrientation(im.width() > im.height() ? QPageLayout::Landscape : QPageLayout::Portrait);
                if (first) {
                    if (!painter.begin(&pdf))
                        return tr("Impossible d'écrire le PDF.");
                    first = false;
                } else {
                    pdf.newPage();
                }
                const QRect page = painter.viewport();
                const QSize s = im.size().scaled(page.size(), Qt::KeepAspectRatio);
                painter.drawImage(QRect(page.x() + (page.width() - s.width()) / 2, page.y() + (page.height() - s.height()) / 2, s.width(), s.height()), im);
                report(++done * 100 / total);
            }
            if (first)
                return tr("Ces images n'ont pas pu être lues.");
            painter.end();
            made << name;
        }
        QMetaObject::invokeMethod(this, [this, made] { Q_EMIT created(made, QStringLiteral("pdf")); }, Qt::QueuedConnection);
        return {};
    });
}

void FileOps::reduceImages(const QList<QUrl> &urls, int maxSide, const QString &format)
{
    QStringList images;
    for (const QUrl &u : urls)
        if (u.isLocalFile() && filetools::isImage(u.toLocalFile()))
            images << u.toLocalFile();
    if (images.isEmpty())
        return;
    begin(tr("Réduction de %n image(s)", "", int(images.size())));
    const QString tag = tr("réduite");
    runInThread([this, images, maxSide, format, tag](const std::function<void(int)> &report) -> QString {
        QStringList made;
        int done = 0;
        for (const QString &path : images) {
            QImageReader r(path);
            r.setAutoTransform(true);
            const QSize orig = r.size();
            if (orig.isValid())
                r.setScaledSize(filetools::reducedSize(orig, maxSide));
            QImage im = r.read();
            if (im.isNull())
                continue;
            QString fmt = format.isEmpty() ? filetools::suffixOf(path) : format;
            if (fmt == QLatin1String("jpeg"))
                fmt = QStringLiteral("jpg");
            if (fmt == QLatin1String("gif") || fmt == QLatin1String("tif") || fmt == QLatin1String("tiff") || fmt == QLatin1String("bmp"))
                fmt = QStringLiteral("png");
            if (fmt == QLatin1String("jpg") && im.hasAlphaChannel()) {   // transparence → fond blanc
                QImage flat(im.size(), QImage::Format_RGB32);
                flat.fill(Qt::white);
                QPainter(&flat).drawImage(0, 0, im);
                im = flat;
            }
            const QDir d = QFileInfo(path).dir();
            const QString name = uniqueName(filetools::reducedName(QFileInfo(path).fileName(), fmt, tag), [&d](const QString &n) { return d.exists(n); });
            QImageWriter w(d.filePath(name), fmt == QLatin1String("jpg") ? "jpeg" : fmt.toLatin1());
            w.setQuality(fmt == QLatin1String("png") ? 90 : 85);
            if (w.write(im))
                made << name;
            report(++done * 100 / int(images.size()));
        }
        if (made.isEmpty())
            return tr("Les images n'ont pas pu être réduites.");
        QMetaObject::invokeMethod(this, [this, made] { Q_EMIT created(made, QStringLiteral("images")); }, Qt::QueuedConnection);
        return {};
    });
}

QStringList FileOps::renamePreview(const QList<QUrl> &urls, const QVariantMap &spec) const
{
    filetools::RenameSpec s;
    s.mode = spec.value(QStringLiteral("mode"), QStringLiteral("number")).toString();
    s.a = spec.value(QStringLiteral("a")).toString();
    s.b = spec.value(QStringLiteral("b")).toString();
    s.digits = spec.value(QStringLiteral("digits"), 3).toInt();
    s.useDate = spec.value(QStringLiteral("useDate")).toBool();
    QStringList names;
    QList<QDateTime> dates;
    for (const QUrl &u : urls) {
        const QFileInfo fi(u.toLocalFile());
        names << fi.fileName();
        if (s.useDate) {
            QDateTime d;
            QFile f(fi.absoluteFilePath());
            if (filetools::isImage(fi.fileName()) && f.open(QIODevice::ReadOnly))
                d = filetools::exifDate(f.read(128 * 1024));
            dates << (d.isValid() ? d : fi.lastModified());
        }
    }
    return filetools::batchNames(names, s, dates);
}

bool FileOps::renameMany(const QList<QUrl> &urls, const QStringList &names)
{
    if (urls.size() != names.size() || urls.isEmpty())
        return false;
    for (const QString &n : names)
        if (!validName(n)) {
            Q_EMIT failed(tr("Nom invalide : « %1 ».").arg(n));
            return false;
        }
    // Deux temps (nom provisoire, puis nom final) : « A → B » et « B → A » dans le même lot marchent.
    QList<QPair<QString, QString>> temp, done;
    int needed = 0;
    for (int i = 0; i < urls.size(); ++i) {
        const QFileInfo fi(urls[i].toLocalFile());
        if (fi.fileName() == names[i])
            continue;
        ++needed;
        const QString t = fi.dir().filePath(QStringLiteral(".vinx-renommage-%1-%2").arg(i).arg(fi.fileName()));
        if (!QFile::rename(fi.absoluteFilePath(), t))
            break;
        temp << qMakePair(t, fi.absoluteFilePath());
    }
    QString error;
    for (int i = 0, k = 0; i < urls.size() && k < temp.size(); ++i) {
        const QFileInfo fi(urls[i].toLocalFile());
        if (fi.fileName() == names[i])
            continue;
        const auto &[t, orig] = temp[k++];
        const QString target = fi.dir().filePath(names[i]);
        if (QFileInfo::exists(target) || !QFile::rename(t, target)) {
            QFile::rename(t, orig);
            error = tr("« %1 » existe déjà.").arg(names[i]);
            continue;
        }
        done << qMakePair(target, orig);
    }
    if (temp.size() < needed)
        error = tr("Certains fichiers n'ont pas pu être renommés.");
    if (!error.isEmpty())
        Q_EMIT failed(error);
    m_lastRename = done;
    QStringList renamedNames;
    for (const auto &p : done)
        renamedNames << QFileInfo(p.first).fileName();
    Q_EMIT renamed(renamedNames);
    return error.isEmpty();
}

bool FileOps::undoRename()
{
    if (m_lastRename.isEmpty())
        return false;
    QStringList back;
    for (const auto &[now, orig] : std::as_const(m_lastRename))
        if (!QFileInfo::exists(orig) && QFile::rename(now, orig))
            back << QFileInfo(orig).fileName();
    m_lastRename.clear();
    Q_EMIT renamed(back);
    return true;
}

void FileOps::sendByEmail(const QList<QUrl> &urls)
{
    QStringList paths;
    for (const QUrl &u : urls)
        if (u.isLocalFile() && QFileInfo(u.toLocalFile()).isFile())
            paths << u.toLocalFile();
    if (paths.isEmpty()) {
        Q_EMIT failed(tr("Seuls des fichiers peuvent être joints (compressez d'abord un dossier en .zip)."));
        return;
    }
    // Client de messagerie par défaut ; Thunderbird reçoit directement les pièces jointes.
    QProcess q;
    q.start(QStringLiteral("xdg-mime"), {QStringLiteral("query"), QStringLiteral("default"), QStringLiteral("x-scheme-handler/mailto")});
    q.waitForFinished(2000);
    const QString handler = QString::fromUtf8(q.readAllStandardOutput()).trimmed();
    const QString tb = QStandardPaths::findExecutable(QStringLiteral("thunderbird"));
    if (!tb.isEmpty() && (handler.isEmpty() || handler.contains(QLatin1String("thunderbird"), Qt::CaseInsensitive))) {
        if (QProcess::startDetached(tb, {QStringLiteral("-compose"), filetools::thunderbirdCompose(paths)}))
            return;
    }
    QStringList args;
    for (const QString &p : paths)
        args << QStringLiteral("--attach") << p;
    if (!QProcess::startDetached(QStringLiteral("xdg-email"), args))
        Q_EMIT failed(tr("Aucune application de messagerie n'est installée (Thunderbird par exemple)."));
}
