// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// One wait per frame (direct mode). prepareApplicationDefaults() makes the
// swap itself wait for the display's refresh, but QtWayland 6 still asks
// Lipstick for a frame callback after each swap and holds the window's next
// update until it comes. With both, the GUI thread steps twice at once and
// then waits: a list's steps came 20, 1, 20, 1 ms apart, so every second
// frame on the screen showed it in the same place. On the Jolla Phone (90 Hz)
// Ryugin's lists moved 55 to 63 times a second, and 78 to 88 with the swap's
// wait alone (1 January 2027).
//
// So the main window's swap asks for no callback. It does when the swap was
// held long (the screen is off): without the callback's answer Qt takes the
// window for hidden and stops drawing. Other windows, a swap on the GUI
// thread and an app that set Qt's own pacing keep Qt's way.

#include "keellauncher.h"
#include "keellauncher_p.h"

#include <QCoreApplication>
#include <QElapsedTimer>
#include <QQuickWindow>
#include <QThread>

#include <dlfcn.h>

namespace {

// Qt's own limit for a callback (QWaylandWindow::mFrameCallbackTimeout).
constexpr qint64 kHeldMs = 100;

// On a main window's render thread, from the end of its drawing to its swap's.
thread_local QElapsedTimer t_swap;

} // namespace

// QtWaylandClient::QWaylandWindow::handleUpdate(), which Qt's EGL swap calls
// once the buffer is committed. The app links this library, so the name is
// found here first; Qt's own is taken from its library.
extern "C" __attribute__((visibility("default"))) void
_ZN15QtWaylandClient14QWaylandWindow12handleUpdateEv(void *window)
{
    if (t_swap.isValid()) {
        const bool held = t_swap.hasExpired(kHeldMs);
        t_swap.invalidate();
        if (!held)
            return;
    }
    using HandleUpdate = void (*)(void *);
    static const auto qtHandleUpdate = [] {
        void *lib = ::dlopen("libQt6WaylandClient.so.6", RTLD_LAZY | RTLD_NOLOAD);
        return lib ? reinterpret_cast<HandleUpdate>(
                         ::dlsym(lib, "_ZN15QtWaylandClient14QWaylandWindow12handleUpdateEv"))
                   : nullptr;
    }();
    if (qtHandleUpdate)
        qtHandleUpdate(window);
}

namespace Keel::detail {

void waitOncePerFrame(QQuickWindow *window)
{
    bool set = false;
    const int nonBlocking = qEnvironmentVariableIntValue("QT_WAYLAND_FORCE_NONBLOCKING_SWAP_SUPPORT", &set);
    if (windowMode() != WindowMode::Direct || !set || nonBlocking != 0)
        return;
    QObject::connect(window, &QQuickWindow::afterRendering, window, [] {
        if (QThread::currentThread() != QCoreApplication::instance()->thread())
            t_swap.start();
    }, Qt::DirectConnection);
}

} // namespace Keel::detail
