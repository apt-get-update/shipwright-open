// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see wallpaperwindow.h.

#include "wallpaperwindow.h"

#include <QCoreApplication>
#include <QPlatformSurfaceEvent>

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
    scheduleVisibility();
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
    m_visibilityPending = false;
    setVisible(m_windowVisible && width() >= 0 && height() >= 0 && m_parentWindow && m_parentWindow->isVisible());
}

bool KeelWallpaperWindow::event(QEvent *event)
{
    if (event->type() == updateVisibilityEvent) {
        updateVisibility();
        return true;
    }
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
