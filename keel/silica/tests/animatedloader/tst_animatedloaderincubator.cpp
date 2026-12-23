// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// AnimatedLoader's finished incubators (plugin/cpp/private/animatedloader.cpp):
// one is deleted by a queued call after its load, and with the loader when
// the loader goes first (a queued call to a destroyed object is dropped).
// Built with KEEL_ANIMATEDLOADER_TESTING, which counts live incubators.

#include <QtTest>
#include <QDir>
#include <QQmlComponent>
#include <QQmlEngine>

#include "private/animatedloader.h"

class tst_AnimatedLoaderIncubator : public QObject
{
    Q_OBJECT

    static QObject *createLoader(QQmlEngine &engine)
    {
        // A local URL: a non-local one (memory:) loads its imports
        // asynchronously, so the component is not ready at create().
        QQmlComponent component(&engine);
        component.setData("import QtQuick\n"
                          "import KeelTest\n"
                          "AnimatedLoader { source: Component { Item {} } }\n",
                          QUrl::fromLocalFile(QDir::temp().absoluteFilePath(
                              QStringLiteral("tst_animatedloaderincubator.qml"))));
        if (!component.isReady()) {
            qWarning() << "component not ready:" << component.status() << component.errorString();
            return nullptr;
        }
        QObject *object = component.create();
        if (!object)
            qWarning() << component.errorString();
        return object;
    }

private slots:
    void initTestCase()
    {
        qmlRegisterType<KeelAnimatedLoader>("KeelTest", 1, 0, "AnimatedLoader");
    }

    // After a load the finished incubator goes at the next event loop turn.
    void freedAfterLoad()
    {
        QQmlEngine engine;
        QScopedPointer<QObject> object(createLoader(engine));
        QVERIFY(object);
        auto *loader = qobject_cast<KeelAnimatedLoader *>(object.data());
        QVERIFY(loader && loader->item());
        QCOMPARE(KeelLoaderIncubator::s_live, 1);
        QTRY_COMPARE(KeelLoaderIncubator::s_live, 0);
    }

    // The loader deleted before that turn: the incubator goes with it.
    void freedWhenLoaderDiesFirst()
    {
        QQmlEngine engine;
        QScopedPointer<QObject> object(createLoader(engine));
        QVERIFY(object);
        QVERIFY(qobject_cast<KeelAnimatedLoader *>(object.data())->item());
        QCOMPARE(KeelLoaderIncubator::s_live, 1);
        object.reset();
        QCOMPARE(KeelLoaderIncubator::s_live, 0);
        QCoreApplication::sendPostedEvents();
        QCoreApplication::processEvents();
        QCOMPARE(KeelLoaderIncubator::s_live, 0);
    }
};

QTEST_MAIN(tst_AnimatedLoaderIncubator)
#include "tst_animatedloaderincubator.moc"
