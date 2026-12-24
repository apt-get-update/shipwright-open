// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperWindow (plugin/cpp/private/wallpaperwindow.cpp), the window under
// the app window that holds the app's own wallpaper:
//
// * shown only while windowVisible, width >= 1, height >= 1 and the parent
//   window is set, visible and already has a platform window;
// * a parent change runs that rule at once (other changes go through one
//   posted event);
// * the transient parent is set before the first show;
// * its own surface creation sets the window property CATEGORY = "wallpaper"
//   (recorded in keelLipstickSent, as ShellClient::setWindowProperty does),
//   before the first show completes;
// * windowWidth / windowHeight writes <= 0 are ignored.
//
// Built with KEEL_HAVE_QPA (the platform native interface); run offscreen.

#include <QtTest>
#include <QWindow>

#include "wallpaperwindow.h"

namespace {
QVariant sentCategory(const QWindow *window)
{
    return window->property("keelLipstickSent").toMap().value(QStringLiteral("CATEGORY"));
}

// What the window carried when its Show event came.
class ShowSpy : public QObject
{
public:
    explicit ShowSpy(QWindow *window) : m_window(window) { window->installEventFilter(this); }

    int shows = 0;
    QWindow *transientParentAtShow = nullptr;
    QVariant categoryAtShow;

protected:
    bool eventFilter(QObject *watched, QEvent *event) override
    {
        if (watched == m_window && event->type() == QEvent::Show) {
            ++shows;
            transientParentAtShow = m_window->transientParent();
            categoryAtShow = sentCategory(m_window);
        }
        return QObject::eventFilter(watched, event);
    }

private:
    QWindow *m_window;
};
} // namespace

class tst_WallpaperWindow : public QObject
{
    Q_OBJECT

    static void showParent(QWindow &parent)
    {
        parent.resize(60, 80);
        parent.show();
        QVERIFY(QTest::qWaitForWindowExposed(&parent));
        QVERIFY(parent.handle());
    }

private slots:
    void zeroHeightIsHidden()
    {
        QWindow parent;
        showParent(parent);
        KeelWallpaperWindow window;
        QCOMPARE(window.height(), 0);
        window.setWindowVisible(true);
        window.setWindowWidth(30);
        window.setParentWindow(&parent);
        QCoreApplication::processEvents();
        QCOMPARE(window.width(), 30);
        QVERIFY2(!window.isVisible(), "height 0: not shown");
        window.setWindowHeight(20);
        QTRY_VERIFY(window.isVisible());
    }

    void zeroWidthIsHidden()
    {
        QWindow parent;
        showParent(parent);
        KeelWallpaperWindow window;
        QCOMPARE(window.width(), 0);
        window.setWindowVisible(true);
        window.setWindowHeight(20);
        window.setParentWindow(&parent);
        QCoreApplication::processEvents();
        QCOMPARE(window.height(), 20);
        QVERIFY2(!window.isVisible(), "width 0: not shown");
        window.setWindowWidth(30);
        QTRY_VERIFY(window.isVisible());
    }

    void parentWithoutPlatformWindowIsWaitedFor()
    {
        // A child window shown while its own parent is not created yet is
        // visible but has no platform window; it gets one (and its
        // SurfaceCreated event) when the top window is created.
        QWindow top;
        top.resize(60, 80);
        QWindow parent(&top);
        parent.resize(40, 40);
        parent.setVisible(true);
        QVERIFY(parent.isVisible());
        QVERIFY(!parent.handle());

        KeelWallpaperWindow window;
        window.setWindowVisible(true);
        window.setWindowWidth(30);
        window.setWindowHeight(20);
        window.setParentWindow(&parent);
        QCoreApplication::processEvents();
        QVERIFY2(!window.isVisible(), "the parent has no platform window yet");

        top.show();
        QVERIFY(parent.handle());
        QTRY_VERIFY2(window.isVisible(), "the parent's surface creation runs the rule again");
    }

    void parentChangeRunsTheRuleAtOnce()
    {
        QWindow parent;
        showParent(parent);
        KeelWallpaperWindow window;
        window.setWindowVisible(true);
        window.setWindowWidth(30);
        window.setWindowHeight(20);
        // No event processing in between: not through the posted event.
        window.setParentWindow(&parent);
        QVERIFY2(window.isVisible(), "shown at the end of the parent change");
        window.setParentWindow(nullptr);
        QVERIFY2(!window.isVisible(), "hidden at the end of the parent change");
    }

    void parentVisibilityIsFollowed()
    {
        QWindow parent;
        showParent(parent);
        KeelWallpaperWindow window;
        window.setWindowVisible(true);
        window.setWindowWidth(30);
        window.setWindowHeight(20);
        window.setParentWindow(&parent);
        QTRY_VERIFY(window.isVisible());
        parent.hide();
        QTRY_VERIFY(!window.isVisible());
        parent.show();
        QTRY_VERIFY(window.isVisible());
        window.setWindowVisible(false);
        QTRY_VERIFY(!window.isVisible());
    }

    void transientParentAndCategoryBeforeFirstShow()
    {
        QWindow parent;
        showParent(parent);
        KeelWallpaperWindow window;
        ShowSpy spy(&window);
        QVERIFY(!sentCategory(&window).isValid());
        window.setWindowVisible(true);
        window.setWindowWidth(30);
        window.setWindowHeight(20);
        window.setParentWindow(&parent);
        QTRY_VERIFY(window.isVisible());
        QCOMPARE(spy.shows, 1);
        QCOMPARE(spy.transientParentAtShow, &parent);
        QCOMPARE(window.transientParent(), &parent);
        QCOMPARE(spy.categoryAtShow, QVariant(QStringLiteral("wallpaper")));
        QCOMPARE(sentCategory(&window), QVariant(QStringLiteral("wallpaper")));
        QCOMPARE(window.parent(), nullptr);
    }

    void categoryOnEverySurfaceCreation()
    {
        KeelWallpaperWindow window;
        window.resize(30, 20);
        window.setProperty("keelLipstickSent", QVariant());
        window.create();
        QVERIFY(window.handle());
        QCOMPARE(sentCategory(&window), QVariant(QStringLiteral("wallpaper")));
        window.destroy();
        window.setProperty("keelLipstickSent", QVariant());
        window.create();
        QCOMPARE(sentCategory(&window), QVariant(QStringLiteral("wallpaper")));
    }

    void sizeWritesAtOrBelowZeroAreIgnored()
    {
        KeelWallpaperWindow window;
        window.setWindowWidth(30);
        window.setWindowHeight(20);
        window.setWindowWidth(0);
        window.setWindowHeight(-5);
        QCOMPARE(window.windowWidth(), 30.0);
        QCOMPARE(window.windowHeight(), 20.0);
    }
};

QTEST_MAIN(tst_WallpaperWindow)
#include "tst_wallpaperwindow.moc"
