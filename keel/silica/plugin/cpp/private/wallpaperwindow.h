// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// WallpaperWindow (Sailfish.Silica.private): the separate window under the
// application window that shows the app's own wallpaper (Silica's BSD
// ApplicationWindow fills it with a Background.WallpaperLoader; it is made
// by ApplicationBackground from its _windowComponent). Clean-room from
// design/silica-spec/6-background-gpu.adoc section 9 (B15 answer) and
// 0-api-reference.adoc. A Qt Quick window:
//
// * windowVisible (default false); parentWindow (weak, default null);
//   windowWidth / windowHeight read the window's geometry; writes <= 0 are
//   ignored, others resize the window.
// * parentWindow becomes the transient parent; its events are filtered (its
//   platform surface being created) and its visibility followed.
// * Shown iff windowVisible, width >= 0, height >= 0, and the parent exists
//   and is visible; re-evaluated through one posted event (several changes
//   coalesce) after windowVisible or size changes, when the parent's
//   visibility changes and when the parent's platform surface is created.
//
// Not in Keel: the platform window property native sets on its own surface
// creation (a Wayland surface hint for Lipstick, name not in the spec).
#ifndef KEEL_WALLPAPERWINDOW_H
#define KEEL_WALLPAPERWINDOW_H

#include <QPointer>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

class KeelWallpaperWindow : public QQuickWindow
{
    Q_OBJECT
    QML_NAMED_ELEMENT(WallpaperWindow)
    Q_PROPERTY(bool windowVisible READ windowVisible WRITE setWindowVisible NOTIFY windowVisibleChanged FINAL)
    Q_PROPERTY(QWindow *parentWindow READ parentWindow WRITE setParentWindow NOTIFY parentWindowChanged FINAL)
    Q_PROPERTY(qreal windowWidth READ windowWidth WRITE setWindowWidth NOTIFY windowWidthChanged FINAL)
    Q_PROPERTY(qreal windowHeight READ windowHeight WRITE setWindowHeight NOTIFY windowHeightChanged FINAL)

public:
    explicit KeelWallpaperWindow(QWindow *parent = nullptr);

    bool windowVisible() const { return m_windowVisible; }
    void setWindowVisible(bool visible);
    QWindow *parentWindow() const { return m_parentWindow; }
    void setParentWindow(QWindow *window);
    qreal windowWidth() const { return width(); }
    void setWindowWidth(qreal width);
    qreal windowHeight() const { return height(); }
    void setWindowHeight(qreal height);

signals:
    void windowVisibleChanged();
    void parentWindowChanged();
    void windowWidthChanged();
    void windowHeightChanged();

protected:
    bool event(QEvent *event) override;
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void scheduleVisibility();
    void updateVisibility();

    bool m_windowVisible = false;
    bool m_visibilityPending = false;
    QPointer<QWindow> m_parentWindow;
    QMetaObject::Connection m_parentVisible;
};

#endif
