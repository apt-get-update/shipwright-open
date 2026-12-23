// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// AnimatedLoader (Sailfish.Silica.private): a loader that keeps the item it
// replaces alive while the QML around it animates the change. API inferred
// from Silica's BSD QML (PageStack.qml, TabView.qml, ApplicationWindow.qml):
// `source` (a URL, a Component, or undefined), load(source, transition,
// properties), `item`, `replacedItem`, `status` (Null, Ready, Loading,
// Error), `errorString`, `asynchronous`, `animating`, and the signals
// aboutToComplete(), initializeItem(item), animate(transition),
// completeAnimation(), error(errorString). From Keel's Silica spec
// (design/silica-spec/1-page-stack.adoc, "AnimatedLoader"): `active`,
// `transitionEnabled`, `transitioning`, transitionComplete() and loaded().
//
// Clean-room behaviour:
//  - aboutToComplete() is emitted while the loader completes, before it
//    loads `source` (when that is still unset, its handler may call load());
//    the first load runs there, before the base class completes;
//  - load() creates the object (in the loader's context for a URL, in the
//    component's own for a Component) with `properties` as initial
//    properties, parented to the loader; asynchronously when `asynchronous`.
//    The component of a URL is made once per engine and kept (a page pushed
//    again does not go through the type loader again);
//  - a new item is announced with initializeItem(item) while it is made;
//  - the swap: when the loader may animate and `transitionEnabled`, the new
//    item becomes `item` and the previous one `replacedItem` (an
//    older replaced item goes at once), then itemChanged(),
//    replacedItemChanged(), animate(""): the argument is always empty, the
//    transition given to load() is not passed on. When `animating` is false
//    after animate() (or later, when it goes false) the swap finishes: the
//    replaced item is destroyed (replacedItemChanged()). Without
//    transitions the previous item is destroyed and the new one stored at
//    once (itemChanged()), and the swap finishes too. "May animate" is false
//    for the first load (inside the completion) and stays false while a
//    synchronous load waits for its component; an asynchronous first load
//    that is ready later is animated;
//  - finishing sets `transitioning` to "another load is pending"; only a
//    true -> false change emits, transitioningChanged() then
//    transitionComplete() (with or without transitions);
//  - `transitioning` becomes true when `source` changes after completion;
//    load() sets it to `active` (new source, or the same one unless
//    undefined): a drop to false is silent. Only false -> true is announced
//    there;
//  - ready: status Ready, the swap, then statusChanged(), then loaded();
//  - a load that starts while an animation runs first emits
//    completeAnimation();
//  - `active` (default true): false unloads (status Null first, the item
//    swapped for none, the pending transition and properties dropped,
//    statusChanged() last) at the next turn of the event loop (Keel's
//    stand-in for the native next polish), as does load() while not
//    active; true again loads the remembered source. With no item there
//    is nothing to swap and `transitioning` stays as it is;
//  - `transitionEnabled` follows the loader's `visible` until written (and
//    after a reset); turning false while `animating` emits
//    completeAnimation();
//  - every new item is culled (not drawn) from its creation until it is
//    swapped in as Ready; an item swapped out is culled again;
//  - the attached object (AnimatedLoader.status, .errorString and
//    .asynchronous on the loaded item) is the item's report to the loader,
//    not a mirror of it: status (default Ready) and errorString are written
//    by the item only, the loader only reads them; the loader writes only
//    `asynchronous`, copied once when the item is made. errorString lives
//    there, not on the loader. At Ready time an item whose status is
//    Loading makes the loader wait (status Loading, the current item kept,
//    nothing emitted) until it writes Ready (the Ready order) or Error (the
//    load fails with its errorString: the item deleted, the Error order);
//    Error or Null at Ready time fails the load at once (error() with the
//    item's errorString; that item is kept, culled and never shown, a child
//    of the loader until the loader goes). A new load or an unload drops a
//    waiting item.
// Not done (Keel loads at once, the native loader in updatePolish): the
// polish-time load.
#ifndef KEEL_ANIMATEDLOADER_H
#define KEEL_ANIMATEDLOADER_H

#include <QPointer>
#include <QQmlComponent>
#include <QQmlIncubator>
#include <QQuickItem>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class KeelAnimatedLoader;
class KeelAnimatedLoaderAttached;

class KeelLoaderIncubator : public QQmlIncubator
{
public:
    KeelLoaderIncubator(KeelAnimatedLoader *loader, IncubationMode mode)
        : QQmlIncubator(mode)
        , m_loader(loader)
    {
    }

protected:
    void setInitialState(QObject *object) override;
    void statusChanged(Status status) override;

private:
    KeelAnimatedLoader *m_loader;
};

class KeelAnimatedLoader : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(AnimatedLoader)
    QML_ATTACHED(KeelAnimatedLoaderAttached)
    Q_PROPERTY(QVariant source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QQuickItem *item READ item NOTIFY itemChanged)
    Q_PROPERTY(QQuickItem *replacedItem READ replacedItem NOTIFY replacedItemChanged)
    Q_PROPERTY(Status status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool asynchronous READ asynchronous WRITE setAsynchronous NOTIFY asynchronousChanged)
    Q_PROPERTY(bool animating READ animating WRITE setAnimating NOTIFY animatingChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool transitioning READ transitioning NOTIFY transitioningChanged)
    Q_PROPERTY(bool transitionEnabled READ transitionEnabled WRITE setTransitionEnabled
                       RESET resetTransitionEnabled NOTIFY transitionEnabledChanged)

public:
    enum Status { Null, Ready, Loading, Error };
    Q_ENUM(Status)

    explicit KeelAnimatedLoader(QQuickItem *parent = nullptr);
    ~KeelAnimatedLoader() override;

    static KeelAnimatedLoaderAttached *qmlAttachedProperties(QObject *object);

    QVariant source() const { return m_source; }
    void setSource(const QVariant &source);
    QQuickItem *item() const { return m_item; }
    QQuickItem *replacedItem() const { return m_replaced; }
    Status status() const { return m_status; }
    bool asynchronous() const { return m_asynchronous; }
    void setAsynchronous(bool a);
    bool animating() const { return m_animating; }
    void setAnimating(bool a);
    bool active() const { return m_active; }
    void setActive(bool active);
    bool transitioning() const { return m_transitioning; }
    bool transitionEnabled() const { return m_transitionEnabled; }
    void setTransitionEnabled(bool enabled);
    void resetTransitionEnabled();

    Q_INVOKABLE void load(const QVariant &source, const QString &transition = QString(),
                          const QVariantMap &properties = QVariantMap());

signals:
    void sourceChanged();
    void itemChanged();
    void replacedItemChanged();
    void statusChanged();
    void asynchronousChanged();
    void animatingChanged();
    void activeChanged();
    void transitioningChanged();
    void transitionEnabledChanged();
    void transitionComplete();
    void loaded();
    void aboutToComplete();
    void initializeItem(QQuickItem *item);
    void animate(const QString &transition);
    void completeAnimation();
    void error(const QString &message);

protected:
    void componentComplete() override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    friend class KeelLoaderIncubator;
    friend class KeelAnimatedLoaderAttached;
    void setStatus(Status status, const QString &errorString = QString());
    void startCreate();
    static QQmlComponent *cachedComponent(QQmlEngine *engine, const QUrl &url, bool asynchronous);
    void created(QObject *object);
    void ready(QQuickItem *item);
    void waitingStatusChanged();
    void failWaiting(QQuickItem *item);
    void dropDeferred();
    void failed(const QString &message);
    void clearReplaced();
    void cancelIncubation();
    void releaseIncubator();
    void swap(QQuickItem *next);
    void finishSwap();
    void unload();
    void scheduleUnload();
    void process();
    static bool isUndefined(const QVariant &source);
    void setTransitioning(bool transitioning);
    void updateTransitionEnabled(bool enabled);

    QVariant m_source;
    QPointer<QQuickItem> m_item;
    QPointer<QQuickItem> m_replaced;
    QPointer<QQmlComponent> m_component;
    // m_component was made from a URL (kept in the engine's cache).
    bool m_urlComponent = false;
    KeelLoaderIncubator *m_incubator = nullptr;
    QMetaObject::Connection m_componentConnection;
    QVariantMap m_properties;
    QString m_transition;
    Status m_status = Null;
    QString m_errorString;
    bool m_asynchronous = false;
    bool m_animating = false;
    bool m_complete = false;
    bool m_loaded = false;
    bool m_active = true;
    bool m_transitioning = false;
    bool m_transitionEnabled = true;
    bool m_transitionEnabledSet = false;
    // The swap may animate (false for the first load).
    bool m_mayAnimate = false;
    // An unload waits for the next turn of the event loop.
    bool m_unloadQueued = false;
    // A load has started and its item is not swapped in yet.
    bool m_loadPending = false;
    // A made item that reported Loading on its attached object: the
    // loader waits for it.
    QPointer<QQuickItem> m_deferred;
};

// AnimatedLoader.status, .errorString and .asynchronous on an item; see
// KeelAnimatedLoader.
class KeelAnimatedLoaderAttached : public QObject
{
    Q_OBJECT
    Q_PROPERTY(KeelAnimatedLoader::Status status READ status WRITE setStatus NOTIFY statusChanged)
    Q_PROPERTY(QString errorString READ errorString WRITE setErrorString NOTIFY errorStringChanged)
    Q_PROPERTY(bool asynchronous READ asynchronous NOTIFY asynchronousChanged)

public:
    explicit KeelAnimatedLoaderAttached(QObject *attachee);

    KeelAnimatedLoader::Status status() const { return m_status; }
    void setStatus(KeelAnimatedLoader::Status status);
    QString errorString() const { return m_errorString; }
    void setErrorString(const QString &errorString);
    bool asynchronous() const { return m_asynchronous; }

    // The loader's one write, when it makes the item.
    void setAsynchronous(bool asynchronous);
    // The loader waiting on this item (null when none).
    void setWaitingLoader(KeelAnimatedLoader *loader) { m_loader = loader; }

signals:
    void statusChanged();
    void errorStringChanged();
    void asynchronousChanged();

private:
    QPointer<KeelAnimatedLoader> m_loader;
    KeelAnimatedLoader::Status m_status = KeelAnimatedLoader::Ready;
    QString m_errorString;
    bool m_asynchronous = false;
};

#endif // KEEL_ANIMATEDLOADER_H
