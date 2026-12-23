// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// PageStackBase's grab conflict, as in Silica (design/silica-spec/1-page-stack.adoc,
// grab-conflict predicate, B16): another item holding the pointer is a conflict
// only when it keeps the mouse grab (keepMouseGrab). keepTouchGrab is not read.
// A child that takes the press and keeps the grab: with keepMouseGrab the
// stack's next move cancels its press; with keepTouchGrab only it does not.

#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtTest>

namespace {

// Takes the left button's press and keeps the grab: the mouse one, or with
// touchOnly only the touch one.
class KeepGrabItem : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(bool touchOnly MEMBER m_touchOnly)
public:
    explicit KeepGrabItem(QQuickItem *parent = nullptr) : QQuickItem(parent)
    {
        setAcceptedMouseButtons(Qt::LeftButton);
    }

protected:
    void mousePressEvent(QMouseEvent *event) override
    {
        event->accept();
        if (m_touchOnly)
            setKeepTouchGrab(true);
        else
            setKeepMouseGrab(true);
    }
    void mouseMoveEvent(QMouseEvent *event) override { event->accept(); }
    void mouseReleaseEvent(QMouseEvent *event) override
    {
        event->accept();
        setKeepMouseGrab(false);
        setKeepTouchGrab(false);
    }

private:
    bool m_touchOnly = false;
};

} // namespace

class tst_PageStackGrab : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase() { qmlRegisterType<KeepGrabItem>("KeelTest", 1, 0, "KeepGrabItem"); }

    void conflict_data()
    {
        QTest::addColumn<bool>("touchOnly");
        QTest::addColumn<bool>("pressedAfterMove");
        QTest::newRow("keepMouseGrab: conflict") << false << false;
        QTest::newRow("keepTouchGrab only: no conflict") << true << true;
    }

    void conflict()
    {
        QFETCH(bool, touchOnly);
        QFETCH(bool, pressedAfterMove);
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        QQmlComponent component(&engine);
        component.setData(
            "import QtQuick\n"
            "import Sailfish.Silica 1.0\n"
            "import Sailfish.Silica.private 1.0 as Private\n"
            "import KeelTest 1.0\n"
            "Item {\n"
            "    width: 400; height: 400\n"
            "    Private.PageStackBase {\n"
            "        objectName: \"stack\"\n"
            "        anchors.fill: parent\n"
            "        _currentContainer: container\n"
            "        currentPage: page\n"
            "        Item { id: container; width: 10; height: 10 }\n"
            "        KeepGrabItem { id: page; objectName: \"keeper\"; anchors.fill: parent }\n"
            "    }\n"
            "}\n",
            QUrl(QStringLiteral("file:///tst_pagestackgrab.qml")));
        QScopedPointer<QObject> obj(component.create());
        QVERIFY2(obj, qPrintable(component.errorString()));
        auto *root = qobject_cast<QQuickItem *>(obj.data());
        auto *stack = root->findChild<QQuickItem *>(QStringLiteral("stack"));
        auto *keeper = root->findChild<QQuickItem *>(QStringLiteral("keeper"));
        QVERIFY(stack && keeper);
        keeper->setProperty("touchOnly", touchOnly);
        QQuickWindow window;
        window.resize(400, 400);
        root->setParentItem(window.contentItem());
        window.show();
        QVERIFY(QTest::qWaitForWindowExposed(&window));

        QTest::mousePress(&window, Qt::LeftButton, {}, QPoint(200, 200));
        QVERIFY2(stack->property("pressed").toBool(), "no grabber yet at the press: pressed");
        QCOMPARE(window.mouseGrabberItem(), keeper);
        // A short move (below the capture threshold) reaches the stack's
        // filter on its way to the keeper.
        QTest::mouseMove(&window, QPoint(205, 200));
        QCOMPARE(stack->property("pressed").toBool(), pressedAfterMove);
        QTest::mouseRelease(&window, Qt::LeftButton, {}, QPoint(205, 200));
        QVERIFY(!stack->property("pressed").toBool());
    }
};

QTEST_MAIN(tst_PageStackGrab)
#include "tst_pagestackgrab.moc"
