// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Performance fixes that show as counts rather than pixels (no spec rule:
// what is drawn stays the same):
// - GlassItem and OverlayGradientBase share one decoded image per file and
//   one texture per window (private/sharedimage.h): two items with the same
//   pattern or noise have materials that compare equal (the renderer can
//   batch them); before, each had a texture of its own.
// - shadersAvailable() is not frozen at its first call: a GlassItem drawn in
//   software before the Silica plugin (and its shaders) loaded gets the GPU
//   material once it is there.
// - RoundedWindowCorners keeps one sceneGraphInvalidated connection, to its
//   current window, however often it moves between windows.
// - PageStackBase reads Theme.startDragDistance once per press, not on every
//   move (a Theme stand-in counts the reads).
// The GPU cases skip on the software scene graph (keel_silica_perf); they run
// as keel_silica_perf_gl on OpenGL under Xvfb.

#include "sharedimage.h"

#include <QFile>
#include <QGuiApplication>
#include <QMetaMethod>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGRendererInterface>
#include <QtTest>
#include <private/qquickitem_p.h>

#include <memory>

namespace {

const char kGlassShader[] = ":/qt/qml/Sailfish/Silica/shaders/glassitem.frag.qsb";

// Counts the live connections to its sceneGraphInvalidated signal.
class CountingWindow : public QQuickWindow
{
public:
    int invalidatedConnections = 0;

protected:
    void connectNotify(const QMetaMethod &signal) override
    {
        if (signal == QMetaMethod::fromSignal(&QQuickWindow::sceneGraphInvalidated))
            ++invalidatedConnections;
        QQuickWindow::connectNotify(signal);
    }
    void disconnectNotify(const QMetaMethod &signal) override
    {
        if (signal == QMetaMethod::fromSignal(&QQuickWindow::sceneGraphInvalidated))
            --invalidatedConnections;
        QQuickWindow::disconnectNotify(signal);
    }
};

} // namespace

// Theme's stand-in: counts reads of startDragDistance.
class FakeTheme : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int startDragDistance READ startDragDistance)
public:
    int startDragDistance() const
    {
        ++reads;
        return distance;
    }
    mutable int reads = 0;
    int distance = 10;
};

class TestPerf : public QObject
{
    Q_OBJECT

private:
    QQuickItem *create(QQmlEngine &engine, const QByteArray &qml, QQuickItem *parent)
    {
        QQmlComponent component(&engine);
        component.setData(qml, QUrl(QStringLiteral("qrc:/tst_perf.qml")));
        auto *item = qobject_cast<QQuickItem *>(component.create());
        if (!item) {
            qWarning() << component.errors();
            return nullptr;
        }
        item->setParent(parent);
        item->setParentItem(parent);
        return item;
    }
    static QSGMaterial *materialOf(QQuickItem *item)
    {
        QSGNode *node = QQuickItemPrivate::get(item)->paintNode;
        if (!node || node->type() != QSGNode::GeometryNodeType)
            return nullptr;
        return static_cast<QSGGeometryNode *>(node)->material();
    }
    static bool software(QQuickWindow &window)
    {
        return window.rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
    }
    // Shows the window and waits for a frame with every item drawn.
    static bool rendered(QQuickWindow &window, const QList<QQuickItem *> &items)
    {
        window.resize(400, 400);
        window.show();
        if (!QTest::qWaitForWindowExposed(&window))
            return false;
        for (QQuickItem *item : items)
            item->update();
        return QTest::qWaitFor([&] {
            for (QQuickItem *item : items) {
                if (!QQuickItemPrivate::get(item)->paintNode)
                    return false;
            }
            return true;
        }, 5000);
    }

private slots:
    // First, before anything loads Sailfish.Silica (its resources hold the
    // shaders).
    void a_shadersFoundLater()
    {
        if (QFile::exists(QString::fromLatin1(kGlassShader)))
            QSKIP("the Silica plugin is already loaded");
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        QQuickWindow window;
        QQuickItem *early = create(engine, "import QtQuick\nimport Sailfish.Silica.private 1.0 as P\n"
                                           "P.GlassItem { width: 40; height: 40 }",
                                   window.contentItem());
        QVERIFY(early);
        QVERIFY(rendered(window, { early }));
        if (software(window))
            QSKIP("the GPU material only");
        QVERIFY2(!QFile::exists(QString::fromLatin1(kGlassShader)), "no shaders yet");
        // The type only: the software node (and its material) is deleted
        // when the item switches to the GPU path, so no pointer is kept.
        QSGMaterial *softwareMaterial = materialOf(early);
        QVERIFY(softwareMaterial);
        QSGMaterialType *before = softwareMaterial->type();
        // Now the Silica plugin loads, with the shaders.
        QQuickItem *later = create(engine, "import QtQuick\nimport Sailfish.Silica 1.0\n"
                                           "import Sailfish.Silica.private 1.0 as P\n"
                                           "P.GlassItem { x: 50; width: 40; height: 40 }",
                                   window.contentItem());
        QVERIFY(later);
        QVERIFY(QFile::exists(QString::fromLatin1(kGlassShader)));
        early->update();
        QTRY_VERIFY(materialOf(later));
        QSGMaterialType *gpu = materialOf(later)->type();
        QVERIFY2(gpu != before, "the later item draws with the glass material");
        // Before: the first answer (no shaders) was kept for good.
        QTRY_COMPARE(materialOf(early) ? materialOf(early)->type() : nullptr, gpu);
    }

    void glassSharesTexture()
    {
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        QQuickWindow window;
        const QByteArray qml = "import QtQuick\nimport Sailfish.Silica 1.0\n"
                               "import Sailfish.Silica.private 1.0 as P\n"
                               "P.GlassItem { width: 40; height: 40 }";
        QQuickItem *a = create(engine, qml, window.contentItem());
        QQuickItem *b = create(engine, qml, window.contentItem());
        QVERIFY(a && b);
        b->setX(50);
        QVERIFY(rendered(window, { a, b }));
        if (software(window))
            QSKIP("the GPU material only");
        QSGMaterial *ma = materialOf(a);
        QSGMaterial *mb = materialOf(b);
        QVERIFY(ma && mb);
        QCOMPARE(ma->type(), mb->type());
        // Same pattern texture and uniforms: equal (before: two textures).
        QCOMPARE(ma->compare(mb), 0);
    }

    void overlayGradientSharesTexture()
    {
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        QQuickWindow window;
        const QByteArray qml = "import QtQuick\nimport Sailfish.Silica 1.0\n"
                               "import Sailfish.Silica.private 1.0 as P\n"
                               "P.OverlayGradientBase { width: 40; height: 40;"
                               " noise: \"qrc:/qt/qml/Sailfish/Silica/private/noise.png\" }";
        QQuickItem *a = create(engine, qml, window.contentItem());
        QQuickItem *b = create(engine, qml, window.contentItem());
        QVERIFY(a && b);
        b->setX(50);
        QVERIFY(rendered(window, { a, b }));
        if (software(window))
            QSKIP("the GPU material only");
        QSGMaterial *ma = materialOf(a);
        QSGMaterial *mb = materialOf(b);
        QVERIFY(ma && mb);
        QCOMPARE(ma->type(), mb->type());
        QCOMPARE(ma->compare(mb), 0);
    }

    // One decoded image per file and format: the same pixels (cacheKey).
    void sharedImageDecodesOnce()
    {
        const QString file = QFINDTESTDATA("../qml/data/background-white.png");
        QVERIFY(!file.isEmpty());
        const QImage a = keel::shared::image(file, QImage::Format_ARGB32_Premultiplied);
        const QImage b = keel::shared::image(file, QImage::Format_ARGB32_Premultiplied);
        QVERIFY(!a.isNull());
        QCOMPARE(a.cacheKey(), b.cacheKey());
        const QImage straight = keel::shared::image(file, QImage::Format_ARGB32);
        QCOMPARE(straight.format(), QImage::Format_ARGB32);
        QVERIFY(keel::shared::image(QStringLiteral("/nonexistent/keel.png"), QImage::Format_ARGB32).isNull());
    }

    void roundedCornersOneConnection()
    {
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        CountingWindow a;
        CountingWindow b;
        const int baseA = a.invalidatedConnections;
        const int baseB = b.invalidatedConnections;
        QQuickItem *corners = create(engine, "import QtQuick\nimport Sailfish.Silica.private 1.0 as P\n"
                                             "P.RoundedWindowCorners { }",
                                     nullptr);
        QVERIFY(corners);
        std::unique_ptr<QQuickItem> owner(corners);
        for (QQuickWindow *w : { static_cast<QQuickWindow *>(&a), static_cast<QQuickWindow *>(&b),
                                 static_cast<QQuickWindow *>(&a), static_cast<QQuickWindow *>(&b),
                                 static_cast<QQuickWindow *>(&a) })
            corners->setParentItem(w->contentItem());
        // Before: 3 on a and 2 on b, one more each move.
        QCOMPARE(a.invalidatedConnections - baseA, 1);
        QCOMPARE(b.invalidatedConnections - baseB, 0);
        corners->setParentItem(nullptr);
        QCOMPARE(a.invalidatedConnections - baseA, 0);
    }

    void pageStackReadsDragDistanceAtPress()
    {
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        FakeTheme theme;
        theme.distance = 10;  // capture past floor(1.5 x 10) = 15
        // keeltheme.h keeps the Theme it found on the engine.
        engine.setProperty("_keel_theme", QVariant::fromValue<QObject *>(&theme));
        QQuickWindow window;
        QQuickItem *stack = create(engine, "import QtQuick\nimport Sailfish.Silica.private 1.0 as P\n"
                                           "P.PageStackBase { width: 400; height: 400; backNavigation: true\n"
                                           "  _currentContainer: container; currentPage: page\n"
                                           "  Item { id: container; width: 10; height: 10 }\n"
                                           "  Item { id: page; anchors.fill: parent } }",
                                   window.contentItem());
        QVERIFY(stack);
        window.resize(400, 400);
        window.show();
        QVERIFY(QTest::qWaitForWindowExposed(&window));
        bool pressed = false;
        QVERIFY(QMetaObject::invokeMethod(stack, "handlePress", Q_RETURN_ARG(bool, pressed),
                                          Q_ARG(QPointF, QPointF(0, 0))));
        QVERIFY(pressed);
        const int atPress = theme.reads;
        QVERIFY2(atPress >= 1, "read at the press");
        bool grabbed = false;
        for (int x = 2; x <= 10; x += 2)
            QVERIFY(QMetaObject::invokeMethod(stack, "handleMove", Q_RETURN_ARG(bool, grabbed),
                                              Q_ARG(QPointF, QPointF(x, 0))));
        // Before: one read per move (5).
        QCOMPARE(theme.reads, atPress);
        // The press's distance holds for the whole press.
        theme.distance = 100;
        for (int x : { 20, 30, 50 })
            QVERIFY(QMetaObject::invokeMethod(stack, "handleMove", Q_RETURN_ARG(bool, grabbed),
                                              Q_ARG(QPointF, QPointF(x, 0))));
        QCOMPARE(stack->property("_leftFlickDifference").toReal(), 20.0);
        QVERIFY(QMetaObject::invokeMethod(stack, "handleRelease"));
    }
};

int main(int argc, char **argv)
{
    // Nodes are read on this thread: render on it too.
    qputenv("QSG_RENDER_LOOP", "basic");
    QGuiApplication app(argc, argv);
    TestPerf test;
    QTEST_SET_MAIN_SOURCE_PATH
    return QTest::qExec(&test, argc, argv);
}

#include "tst_perf.moc"
