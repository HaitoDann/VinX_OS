#include <QClipboard>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QtTest>

#include "studiofile.h"

// VinX Studio (ADR 0084), fenêtre complète : aucun travail perdu à l'enregistrement, à la fermeture,
// quand un autre programme change le fichier, ou au collage d'une réponse.
class TestStudio : public QObject
{
    Q_OBJECT
    QTemporaryDir m_dir;
    QScopedPointer<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_win = nullptr;
    QObject *m_doc = nullptr;
    QString m_file;
    const QByteArray m_page = "import QtQuick\nimport Vinx.Theme\nimport Vinx.Controls\n\nColumn {\n    Label { text: \"un\" }\n}\n";

    QByteArray disk() const { QFile f(m_file); return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray(); }
    void put(const QByteArray &data)
    {
        QFile f(m_file);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(data);
    }
    // Remplace le fichier comme un éditeur : écrire à côté puis renommer.
    void replace(const QByteArray &data)
    {
        QSaveFile f(m_file);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(data);
        QVERIFY(f.commit());
    }
    QString text() const { return m_doc->property("text").toString(); }
    void add(const char *type) { QVERIFY(QMetaObject::invokeMethod(m_doc, "add", Q_ARG(QVariant, QString::fromLatin1(type)), Q_ARG(QVariant, QVariant()), Q_ARG(QVariant, QVariant()))); }
    QQuickItem *button(const QString &label) const
    {
        QList<QQuickItem *> todo{m_win->contentItem()};
        while (!todo.isEmpty()) {
            QQuickItem *it = todo.takeFirst();
            if (it->isVisible() && it->property("text").toString() == label && it->metaObject()->indexOfSignal("clicked()") >= 0)
                return it;
            todo << it->childItems();
        }
        return nullptr;
    }
    void click(const QString &label)
    {
        QQuickItem *b = nullptr;
        QTRY_VERIFY2((b = button(label)), qPrintable(label));
        QTRY_VERIFY(b->mapToScene({0, 0}).x() > 0);
        QTest::qWait(250);   // fin de l'animation d'ouverture du panneau
        QTest::mouseClick(m_win, Qt::LeftButton, {}, b->mapToScene({b->width() / 2, b->height() / 2}).toPoint());
    }

private Q_SLOTS:
    void init()
    {
        m_file = m_dir.filePath(QStringLiteral("mon écran #1.qml"));   // nom à échapper dans une adresse
        put(m_page);
        m_engine.reset(new QQmlApplicationEngine);
        m_engine->addImportPath(QStringLiteral(VINX_BUILD_QML_DIR));
        m_engine->setInitialProperties({{QStringLiteral("file"), m_file}});
        m_engine->load(QUrl(QStringLiteral("qrc:/qt/qml/Vinx/Studio/Main.qml")));
        QVERIFY(!m_engine->rootObjects().isEmpty());
        m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().constFirst());
        QVERIFY(m_win);
        m_doc = m_win->property("document").value<QObject *>();
        QVERIFY(m_doc);
        QCOMPARE(text().toUtf8(), m_page);
    }
    void cleanup() { m_engine.reset(); }

    void saveWritesTheFile()
    {
        add("Button");
        QVERIFY(m_doc->property("dirty").toBool());
        click(QStringLiteral("Enregistrer"));
        QCOMPARE(QString::fromUtf8(disk()), text());
        QVERIFY(text().contains(QLatin1String("Button {")));
        QVERIFY(!m_doc->property("dirty").toBool());
        QTest::qWait(300);   // notre propre écriture n'est pas prise pour celle d'un autre
        QVERIFY(!m_win->property("diskConflict").toBool());
    }
    void changesElsewhereAreFollowed()
    {
        for (const char *word : {"deux", "trois"}) {   // deux fois : le suivi survit au remplacement du fichier
            replace(QByteArray(m_page).replace("un\"", QByteArray(word) + "\""));
            QTRY_VERIFY(text().contains(QLatin1String(word)));
            QVERIFY(!m_doc->property("dirty").toBool());
        }
        QMetaObject::invokeMethod(m_doc, "undo");
        QVERIFY(text().contains(QLatin1String("deux")));
    }
    void conflictNeverOverwrites()
    {
        add("Button");
        const QByteArray other = QByteArray(m_page).replace("un", "ailleurs");
        replace(other);
        QTRY_VERIFY(m_win->property("diskConflict").toBool());
        QVERIFY(text().contains(QLatin1String("Button")));
        click(QStringLiteral("Enregistrer"));               // refusé tant que l'on n'a pas choisi
        QCOMPARE(disk(), other);
        click(QStringLiteral("Charger l'autre version"));
        QCOMPARE(text().toUtf8(), other);
        QMetaObject::invokeMethod(m_doc, "undo");           // ma version reste récupérable
        QVERIFY(text().contains(QLatin1String("Button")));
    }
    void conflictKeepMine()
    {
        add("Button");
        replace(QByteArray(m_page).replace("un", "ailleurs"));
        QTRY_VERIFY(m_win->property("diskConflict").toBool());
        click(QStringLiteral("Garder la mienne"));
        QCOMPARE(QString::fromUtf8(disk()), text());
        QVERIFY(!m_win->property("diskConflict").toBool());
    }
    void closingAsksFirst()
    {
        add("Button");
        m_win->close();
        QVERIFY(m_win->isVisible());
        click(QStringLiteral("Annuler"));
        QTest::qWait(250);
        QVERIFY(m_win->isVisible());
        QCOMPARE(disk(), m_page);
        m_win->close();
        click(QStringLiteral("Ne pas enregistrer"));
        QTRY_VERIFY(!m_win->isVisible());
        QCOMPARE(disk(), m_page);
    }
    void pasteAnswer()
    {
        click(QStringLiteral("Claude"));
        click(QStringLiteral("Copier la demande"));
        const QString request = QGuiApplication::clipboard()->text();
        QVERIFY(request.contains(QString::fromUtf8(m_page)));
        QVERIFY(request.contains(QLatin1String("SegmentedControl")));
        QGuiApplication::clipboard()->setText(QStringLiteral("Désolé, je ne peux pas."));
        click(QStringLiteral("Coller la réponse"));
        QCOMPARE(text().toUtf8(), m_page);
        QGuiApplication::clipboard()->setText(QStringLiteral("Voici :\n```qml\n") + QString::fromUtf8(QByteArray(m_page).replace("un", "claude")) + QStringLiteral("```\n"));
        click(QStringLiteral("Coller la réponse"));
        QVERIFY(text().contains(QLatin1String("claude")));
        QCOMPARE(disk(), m_page);                           // rien n'est écrit sans « Enregistrer »
    }
    void placeOnDesktop()
    {
        const QString placed = QString::fromUtf8(qgetenv("XDG_DATA_HOME")) + QStringLiteral("/vinx/widgets/essai.qml");
        const auto content = [&] { QFile f(placed); return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray(); };
        const QByteArray widget = "import QtQuick\nimport Vinx.Theme\nimport Vinx.Controls\nimport Vinx.Shell\n\nWidget {\n    key: \"essai\"\n    Column { Label { text: \"un\" } }\n}\n";
        QFile::remove(placed);
        replace(widget);
        click(QStringLiteral("Poser sur le bureau"));
        QTRY_COMPARE(content(), widget);
        // Le même document met à jour sans question.
        replace(QByteArray(widget).replace("un", "deux"));
        click(QStringLiteral("Mettre à jour sur le bureau"));
        QTRY_VERIFY(content().contains("deux"));
        // Un autre document au même identifiant : demander avant de remplacer.
        cleanup();
        init();
        replace(QByteArray(widget).replace("un", "autre"));
        click(QStringLiteral("Poser sur le bureau"));
        QTest::qWait(300);
        QVERIFY(content().contains("deux"));
        click(QStringLiteral("Remplacer"));
        QTRY_VERIFY(content().contains("autre"));
        // Avec du code : refusé, et dit.
        replace(QByteArray(widget).replace("text: \"un\"", "text: Session.user"));
        click(QStringLiteral("Mettre à jour sur le bureau"));
        QVERIFY(m_win->property("notice").toString().contains(QLatin1String("code")));
        QVERIFY(content().contains("autre"));
    }
    // Frappe dans la vue QML encore en attente : enregistrée quand même.
    void typingIsFlushedBySave()
    {
        QQuickItem *code = m_win->findChild<QQuickItem *>(QStringLiteral("studioCode"));
        QVERIFY(code);
        code->setProperty("text", QString::fromUtf8(QByteArray(m_page).replace("un", "frappe")));
        click(QStringLiteral("Enregistrer"));
        QVERIFY(disk().contains("frappe"));
    }
};

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    qmlRegisterSingletonType<StudioFile>("Vinx.Studio", 1, 0, "StudioFile", [](QQmlEngine *, QJSEngine *) -> QObject * { return new StudioFile; });
    TestStudio t;
    return QTest::qExec(&t, argc, argv);
}

#include "tst_studio.moc"
