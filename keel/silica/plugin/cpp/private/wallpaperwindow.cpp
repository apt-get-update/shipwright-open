// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see wallpaperwindow.h.

#include "wallpaperwindow.h"

#include <QGuiApplication>
#include <QPlatformSurfaceEvent>
#include <QVariantMap>
#if defined(KEEL_HAVE_QPA)
#include <qpa/qplatformnativeinterface.h>
#endif

static const QEvent::Type updateVisibilityEvent = static_cast<QEvent::Type>(QEvent::registerEventType());

KeelWallpaperWindow::KeelWallpaperWindow(QWindow *parent)
    : QQuickWindow(parent)
{
    connect(this, &QWindow::widthChanged, this, &KeelWallpaperWindow::windowWidthChanged);
    connect(this, &QWindow::heightChanged, this, &KeelWallpaperWindow::windowHeightChanged);
}

void KeelWallpaperWindow::setWindowVisible(bool visible)
{
    if (m_windowVisible == visible)
        return;
    m_windowVisible = visible;
    emit windowVisibleChanged();
    scheduleVisibility();
}

void KeelWallpaperWindow::setParentWindow(QWindow *window)
{
    if (m_parentWindow == window)
        return;
    if (m_parentWindow) {
        m_parentWindow->removeEventFilter(this);
        disconnect(m_parentVisible);
    }
    m_parentWindow = window;
    emit parentWindowChanged();
    setTransientParent(window);
    if (window) {
        window->installEventFilter(this);
        m_parentVisible = connect(window, &QWindow::visibleChanged, this, &KeelWallpaperWindow::scheduleVisibility);
    }
    // At once, not through the posted event (a pending one still runs).
    updateVisibility();
}

void KeelWallpaperWindow::setWindowWidth(qreal width)
{
    if (width <= 0)
        return;
    resize(qRound(width), height());
    scheduleVisibility();
}

void KeelWallpaperWindow::setWindowHeight(qreal height)
{
    if (height <= 0)
        return;
    resize(width(), qRound(height));
    scheduleVisibility();
}

void KeelWallpaperWindow::scheduleVisibility()
{
    if (m_visibilityPending)
        return;
    m_visibilityPending = true;
    QCoreApplication::postEvent(this, new QEvent(updateVisibilityEvent));
}

void KeelWallpaperWindow::updateVisibility()
{
    // A parent that is visible may still have no platform window: a child
    // window whose own parent is not created yet. Its surface creation
    // (eventFilter) runs this again.
    setVisible(m_windowVisible && width() >= 1 && height() >= 1 && m_parentWindow && m_parentWindow->isVisible()
               && m_parentWindow->handle());
}

void KeelWallpaperWindow::setCategory()
{
#if defined(KEEL_HAVE_QPA)
    QPlatformNativeInterface *native = QGuiApplication::platformNativeInterface();
    if (!native)
        return;
    const QString name = QStringLiteral("CATEGORY");
    const QVariant value = QStringLiteral("wallpaper");
    native->setWindowProperty(handle(), name, value);
    QVariantMap sent = property("keelLipstickSent").toMap();
    sent.insert(name, value);
    setProperty("keelLipstickSent", sent);
#endif
}

bool KeelWallpaperWindow::event(QEvent *event)
{
    if (event->type() == updateVisibilityEvent) {
        m_visibilityPending = false;
        updateVisibility();
        return true;
    }
    // Sent once per surface creation, before the show completes.
    if (event->type() == QEvent::PlatformSurface
            && static_cast<QPlatformSurfaceEvent *>(event)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceCreated
            && handle())
        setCategory();
    return QQuickWindow::event(event);
}

bool KeelWallpaperWindow::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == m_parentWindow && event->type() == QEvent::PlatformSurface
            && static_cast<QPlatformSurfaceEvent *>(event)->surfaceEventType()
                   == QPlatformSurfaceEvent::SurfaceCreated)
        scheduleVisibility();
    return QQuickWindow::eventFilter(watched, event);
}
