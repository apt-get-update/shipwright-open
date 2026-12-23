// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Keel's types found through the engine's own import paths when Keel is on
// them only (addImportPath(), no QML_IMPORT_PATH), as in an app that adds
// its own path: qmlTypeId() resolves a type no document has loaded yet
// with a temporary engine, which misses that path. One case per process
// (tests/CMakeLists.txt): once Keel is loaded, every lookup finds it.
// Run with KEEL_THEME_PIXEL_RATIO=1.5, KEEL_THEME_HIGHLIGHT_COLOR=#00ff00
// and KEEL_THEME_COLOR_SCHEME=darkonlight.

#include <QImage>
#include <QPainter>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QTemporaryDir>
#include <QtTest>

class tst_EngineLookup : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase()
    {
        QVERIFY(qEnvironmentVariableIsEmpty("QML_IMPORT_PATH"));
        QVERIFY(qEnvironmentVariableIsEmpty("QML2_IMPORT_PATH"));
        QVERIFY(m_dir.isValid());
        for (const auto &[name, color] : { std::pair { "dark", QColor(Qt::white) },
                                           std::pair { "light", QColor(40, 40, 40) } }) {
            QImage img(64, 64, QImage::Format_ARGB32_Premultiplied);
            img.fill(color);
            QVERIFY(img.save(m_dir.path() + QStringLiteral("/icon-m-file-pdf-%1.png").arg(QLatin1String(name))));
        }
        qputenv("KEEL_THEME_ICON_DIRS", m_dir.path().toLocal8Bit());
        m_engine.addImportPath(qEnvironmentVariable("KEEL_TEST_QML_DIR", QStringLiteral(KEEL_QML_DIR)));
    }

    // silicaplugin.cpp followAmbience(): the "theme" image provider follows
    // Keel.Ambience's scheme (a light ambience: the -light icon variants).
    void themeProviderFollowsAmbience()
    {
        QScopedPointer<QObject> root(create("import QtQuick\nimport Sailfish.Silica 1.0\nItem {}\n"));
        QVERIFY(root);
        auto *provider = static_cast<QQuickImageProvider *>(m_engine.imageProvider(QStringLiteral("theme")));
        QVERIFY(provider);
        QTRY_COMPARE_WITH_TIMEOUT(QColor(provider->requestImage(QStringLiteral("icon-m-file-pdf"), nullptr, QSize())
                                             .pixel(32, 32)),
                                  QColor(40, 40, 40), 3000);
    }

    // palette.cpp KeelPalette::ambience(): a palette's colours are the
    // ambience's, not Keel's no-engine defaults.
    void paletteFindsAmbience()
    {
        QScopedPointer<QObject> root(create("import QtQuick\nimport Sailfish.Silica 1.0\nSilicaItem {\n"
                                            "    property color highlight: palette.highlightColor\n"
                                            "    property int scheme: palette.colorScheme\n}\n"));
        QVERIFY(root);
        QTRY_COMPARE(root->property("highlight").value<QColor>(), QColor(0, 255, 0));
        QCOMPARE(root->property("scheme").toInt(), 1);
    }

    // private/keeltheme.h keel::theme(): a private item reads Theme (a
    // GlassItem's implicit size is Theme.itemSizeMedium: 150 at 1.5).
    void privateItemFindsTheme()
    {
        QScopedPointer<QObject> root(create("import QtQuick\nimport Sailfish.Silica.private 1.0\nGlassItem {}\n"));
        QVERIFY(root);
        QTRY_COMPARE(root->property("implicitWidth").toReal(), 150.0);
    }

private:
    QObject *create(const char *qml)
    {
        QQmlComponent component(&m_engine);
        component.setData(qml, QUrl(QStringLiteral("file:///tst_enginelookup.qml")));
        QObject *o = component.create();
        if (!o)
            qWarning() << component.errorString();
        return o;
    }

    QTemporaryDir m_dir;
    QQmlEngine m_engine;
};

QTEST_MAIN(tst_EngineLookup)
#include "tst_enginelookup.moc"
