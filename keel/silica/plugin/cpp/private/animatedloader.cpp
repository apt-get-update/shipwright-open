// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see animatedloader.h.

#include "animatedloader.h"

#include <QHash>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlProperty>
#include <QQuickWindow>
#include <QTimer>
#include <QtQuick/private/qquickitem_p.h>

namespace {

KeelAnimatedLoaderAttached *attachedOf(QObject *object, bool create = false)
{
    return object ? qobject_cast<KeelAnimatedLoaderAttached *>(
                        qmlAttachedPropertiesObject<KeelAnimatedLoader>(object, create))
                  : nullptr;
}

void setCulled(QQuickItem *item, bool culled)
{
    if (item)
        QQuickItemPrivate::get(item)->setCulled(culled);
}

} // namespace

// Defaults: Ready, no error string, not asynchronous; an item that never
// writes its attached object is ready at once.
KeelAnimatedLoaderAttached::KeelAnimatedLoaderAttached(QObject *attachee)
    : QObject(attachee)
{
}

// The item's report: a loader waiting on this item acts on it first, the
// attached statusChanged() comes last.
void KeelAnimatedLoaderAttached::setStatus(KeelAnimatedLoader::Status status)
{
    if (status == m_status)
        return;
    m_status = status;
    if (KeelAnimatedLoader *loader = m_loader; loader && loader->m_deferred == parent())
        loader->waitingStatusChanged();
    emit statusChanged();
}

void KeelAnimatedLoaderAttached::setErrorString(const QString &errorString)
{
    if (errorString == m_errorString)
        return;
    m_errorString = errorString;
    emit errorStringChanged();
}

void KeelAnimatedLoaderAttached::setAsynchronous(bool asynchronous)
{
    if (asynchronous == m_asynchronous)
        return;
    m_asynchronous = asynchronous;
    emit asynchronousChanged();
}

// An Item root: culled, parented to the loader, its attached object (made
// now) given the loader's `asynchronous`; then the properties and
// initializeItem().
void KeelLoaderIncubator::setInitialState(QObject *object)
{
    auto *item = qobject_cast<QQuickItem *>(object);
    setCulled(item, true);
    if (item)
        item->setParentItem(m_loader);
    object->setParent(m_loader);
    if (item) {
        if (auto *attached = attachedOf(item, true))
            attached->setAsynchronous(m_loader->m_asynchronous);
    }
    for (auto it = m_loader->m_properties.cbegin(); it != m_loader->m_properties.cend(); ++it) {
        QQmlProperty prop(object, it.key());
        if (prop.isValid() && prop.isWritable())
            prop.write(it.value());
    }
    if (auto *item = qobject_cast<QQuickItem *>(object))
        emit m_loader->initializeItem(item);
}

void KeelLoaderIncubator::statusChanged(Status status)
{
    if (status == Ready)
        m_loader->created(object());
    else if (status == Error) {
        QString message;
        for (const QQmlError &e : errors())
            message += e.toString() + QLatin1Char('\n');
        m_loader->failed(message.trimmed());
    }
}

KeelAnimatedLoader::KeelAnimatedLoader(QQuickItem *parent)
    : QQuickItem(parent)
{
}

// The finished incubators whose queued delete has not run yet go too (a
// queued call to a destroyed loader is dropped).
KeelAnimatedLoader::~KeelAnimatedLoader()
{
    cancelIncubation();
    qDeleteAll(m_finishedIncubators);
    m_finishedIncubators.clear();
}

KeelAnimatedLoaderAttached *KeelAnimatedLoader::qmlAttachedProperties(QObject *object)
{
    return new KeelAnimatedLoaderAttached(object);
}

void KeelAnimatedLoader::setAsynchronous(bool a)
{
    if (a == m_asynchronous)
        return;
    m_asynchronous = a;
    emit asynchronousChanged();
}

void KeelAnimatedLoader::setAnimating(bool a)
{
    if (a == m_animating)
        return;
    m_animating = a;
    emit animatingChanged();
    if (!m_animating)
        finishSwap();
}

void KeelAnimatedLoader::setActive(bool active)
{
    if (active == m_active)
        return;
    m_active = active;
    if (m_complete) {
        m_loadPending = true;
        requestLoad();
    }
    emit activeChanged();
}

// The load (or unload) runs in the next polish; once while one is
// requested. With no visible window to polish the loader, a zero-delay
// timer runs it instead. Before completion the completion loads.
void KeelAnimatedLoader::requestLoad()
{
    if (!m_complete || m_polishRequested)
        return;
    m_polishRequested = true;
    polish();
    QQuickWindow *w = window();
    if (!w || !w->isVisible())
        QTimer::singleShot(0, this, [this] { runPendingLoad(); });
}

void KeelAnimatedLoader::runPendingLoad()
{
    if (!m_polishRequested)
        return;
    m_polishRequested = false;
    process();
}

void KeelAnimatedLoader::updatePolish()
{
    QQuickItem::updatePolish();
    runPendingLoad();
}

void KeelAnimatedLoader::updateTransitionEnabled(bool enabled)
{
    if (enabled == m_transitionEnabled)
        return;
    m_transitionEnabled = enabled;
    emit transitionEnabledChanged();
    if (!m_transitionEnabled && m_animating)
        emit completeAnimation();
}

void KeelAnimatedLoader::setTransitionEnabled(bool enabled)
{
    m_transitionEnabledSet = true;
    updateTransitionEnabled(enabled);
}

void KeelAnimatedLoader::resetTransitionEnabled()
{
    m_transitionEnabledSet = false;
    updateTransitionEnabled(isVisible());
}

void KeelAnimatedLoader::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickItem::itemChange(change, value);
    if (change == ItemVisibleHasChanged && !m_transitionEnabledSet)
        updateTransitionEnabled(value.boolValue);
}

// Only a false -> true change is announced; true -> false is the Finish
// rule's (finishSwap) or silent (load() while not active).
void KeelAnimatedLoader::setTransitioning(bool transitioning)
{
    const bool was = m_transitioning;
    m_transitioning = transitioning;
    if (!was && transitioning)
        emit transitioningChanged();
}

// `next` (null to unload) replaces the item: animated (animate(""), the
// replaced item kept until `animating` is false) when the loader may
// animate and transitions apply, else at once.
void KeelAnimatedLoader::swap(QQuickItem *next)
{
    m_loadPending = false;
    if (m_mayAnimate && m_transitionEnabled) {
        if (QQuickItem *older = m_replaced) {
            m_replaced = nullptr;
            setCulled(older, true);
            older->setParentItem(nullptr);
            older->setVisible(false);
            older->deleteLater();
        }
        m_replaced = m_item;
        m_item = next;
        emit itemChanged();
        emit replacedItemChanged();
        emit animate(QStringLiteral(""));
        if (!m_animating)
            finishSwap();
        return;
    }
    if (QQuickItem *old = m_item) {
        setCulled(old, true);
        old->setParentItem(nullptr);
        old->setVisible(false);
        old->deleteLater();
    }
    m_item = next;
    emit itemChanged();
    finishSwap();
}

void KeelAnimatedLoader::finishSwap()
{
    clearReplaced();
    const bool was = m_transitioning;
    m_transitioning = m_loadPending;
    if (was && !m_transitioning) {
        emit transitioningChanged();
        emit transitionComplete();
    }
}

// No item (or none for long), status Null, the pending transition and
// properties dropped; the source is kept for when it is active again. The
// status is Null before the swap signals, statusChanged comes last. With no
// item there is nothing to swap and `transitioning` stays as it is.
void KeelAnimatedLoader::unload()
{
    cancelIncubation();
    disconnect(m_componentConnection);
    m_component = nullptr;
    m_urlComponent = false;
    const bool statusChange = m_status != Null || !m_errorString.isEmpty();
    m_status = Null;
    m_errorString.clear();
    m_properties.clear();
    m_transition.clear();
    m_loadPending = false;
    if (m_item)
        swap(nullptr);
    if (statusChange)
        emit statusChanged();
}

// aboutToComplete, the first load (not animated: the item is not complete
// yet), then the base class's completion.
void KeelAnimatedLoader::componentComplete()
{
    emit aboutToComplete();
    m_complete = true;
    m_polishRequested = false;
    if (m_active && !isUndefined(m_source))
        process();
    QQuickItem::componentComplete();
}

void KeelAnimatedLoader::setSource(const QVariant &source)
{
    if (source == m_source && m_loaded)
        return;
    if (!m_complete) {
        m_source = source;
        emit sourceChanged();
        return;
    }
    if (source != m_source) {
        setTransitioning(true);
        m_source = source;
        emit sourceChanged();
    }
    m_transition.clear();
    m_properties.clear();
    m_loadPending = true;
    requestLoad();
}

void KeelAnimatedLoader::cancelIncubation()
{
    dropDeferred();
    if (m_incubator) {
        m_incubator->clear();
        delete m_incubator;
        m_incubator = nullptr;
    }
}

// A waiting item that a new load or an unload supersedes never comes in.
void KeelAnimatedLoader::dropDeferred()
{
    if (QQuickItem *item = m_deferred) {
        m_deferred = nullptr;
        if (auto *attached = attachedOf(item))
            attached->setWaitingLoader(nullptr);
        item->setParentItem(nullptr);
        item->deleteLater();
    }
}

void KeelAnimatedLoader::clearReplaced()
{
    if (!m_replaced)
        return;
    QQuickItem *old = m_replaced;
    m_replaced = nullptr;
    emit replacedItemChanged();
    setCulled(old, true);
    old->setParentItem(nullptr);
    old->setVisible(false);
    old->deleteLater();
}

namespace {

// The components AnimatedLoaders made from URLs, per engine (a child of the
// engine, so gone with it). One that failed is not kept.
class KeelLoaderComponentCache : public QObject
{
public:
    QHash<QUrl, QPointer<QQmlComponent>> components;
};

} // namespace

QQmlComponent *KeelAnimatedLoader::cachedComponent(QQmlEngine *engine, const QUrl &url, bool asynchronous)
{
    static QHash<QQmlEngine *, KeelLoaderComponentCache *> caches;
    KeelLoaderComponentCache *&cache = caches[engine];
    if (!cache) {
        cache = new KeelLoaderComponentCache;
        cache->setParent(engine);
        QObject::connect(engine, &QObject::destroyed, [engine] { caches.remove(engine); });
    }
    QPointer<QQmlComponent> &component = cache->components[url];
    if (component && component->isError()) {
        component->deleteLater();
        component = nullptr;
    }
    if (!component)
        component = new QQmlComponent(engine, url,
                                      asynchronous ? QQmlComponent::Asynchronous : QQmlComponent::PreferSynchronous,
                                      cache);
    return component;
}

bool KeelAnimatedLoader::isUndefined(const QVariant &source)
{
    return !source.isValid() || source.isNull()
           || (source.metaType().id() == QMetaType::QString && source.toString().isEmpty());
}

// Stores the request and requests the polish that loads it;
// `transitioning` := `active` for a new source, or for the same one unless
// it is undefined (only false -> true is announced). Before completion the
// completion loads it; while not active the polish unloads.
void KeelAnimatedLoader::load(const QVariant &source, const QString &transition, const QVariantMap &properties)
{
    // Stored, never passed on: animate() always gets "".
    m_transition = transition;
    m_properties = properties;
    m_loadPending = true;
    requestLoad();
    if (source != m_source) {
        setTransitioning(m_active);
        m_source = source;
        emit sourceChanged();
    } else if (!isUndefined(source)) {
        setTransitioning(m_active);
    }
}

// The polish body (also run by the completion for the first load). No
// completeAnimation() here: only the transitionEnabled rule emits it.
void KeelAnimatedLoader::process()
{
    const quint64 serial = ++m_polishSerial;
    if (!m_active) {
        unload();
        return;
    }
    cancelIncubation();
    // A load of a component that is still loading is superseded.
    disconnect(m_componentConnection);
    m_loaded = true;

    m_component = nullptr;
    m_urlComponent = false;

    const QVariant source = m_source;
    auto *obj = source.value<QObject *>();
    if (auto *component = qobject_cast<QQmlComponent *>(obj)) {
        m_component = component;
    } else if (isUndefined(source)) {
        // Unload: the current item goes (animated out when transitions apply).
        unload();
        return;
    } else {
        QUrl url = source.toUrl();
        if (!url.isValid() || url.isEmpty())
            url = QUrl(source.toString());
        QQmlContext *context = qmlContext(this);
        if (context)
            url = context->resolvedUrl(url);
        QQmlEngine *engine = qmlEngine(this);
        if (!engine) {
            failed(QStringLiteral("AnimatedLoader: no QML engine"));
            return;
        }
        m_component = cachedComponent(engine, url, m_asynchronous);
        m_urlComponent = true;
    }

    // May animate: not for the first load (inside the completion), and not
    // when that load waits for its component synchronously.
    m_mayAnimate = isComponentComplete();
    // Loading is set without a signal: a creation that is ready at once
    // announces only Ready. It is announced at the end of this body when
    // it still holds (and no load started meanwhile from a handler).
    const Status before = m_status;
    m_status = Loading;
    m_errorString.clear();
    const auto announceLoading = [this, serial, before] {
        if (serial == m_polishSerial && m_status == Loading && before != Loading)
            emit statusChanged();
    };
    if (m_component->isLoading()) {
        if (!m_asynchronous)
            qWarning().noquote() << "AnimatedLoader:" << m_source.toString()
                                 << "is still loading; the item is created when it has loaded";
        m_componentConnection = connect(m_component, &QQmlComponent::statusChanged, this,
                                        [this, c = m_component.data()]() {
                                            if (c != m_component || c->isLoading())
                                                return;
                                            disconnect(m_componentConnection);
                                            startCreate();
                                        });
        if (m_asynchronous)
            m_mayAnimate = true;
        announceLoading();
        return;
    }
    startCreate();
    if (m_asynchronous || m_status != Loading)
        m_mayAnimate = true;
    announceLoading();
}

void KeelAnimatedLoader::startCreate()
{
    if (!m_component)
        return;
    if (m_component->isError()) {
        failed(m_component->errorString());
        return;
    }
    QQmlContext *context = m_component->creationContext();
    if (!context || m_urlComponent)
        context = qmlContext(this);
    m_incubator = new KeelLoaderIncubator(this, m_asynchronous ? QQmlIncubator::Asynchronous
                                                                : QQmlIncubator::Synchronous);
    m_component->create(*m_incubator, context);
}

void KeelAnimatedLoader::created(QObject *object)
{
    auto *item = qobject_cast<QQuickItem *>(object);
    releaseIncubator();
    if (!item) {
        delete object;
        failed(QStringLiteral("AnimatedLoader: the component did not create an Item"));
        return;
    }
    // The item's report (read, never made here): none or Ready, ready at
    // once; Loading, wait for it (status Loading, nothing emitted, the item
    // culled and not `item` yet); Error or Null, the load fails with the
    // item's errorString (even empty). That item is not deleted: it stays a
    // culled, never-shown child of the loader (object and visual parent),
    // past later loads and unloads, until the loader goes. Its later status
    // writes reach nobody: the loader does not wait on it.
    auto *attached = attachedOf(item);
    const Status reported = attached ? attached->status() : Ready;
    if (reported == Loading) {
        m_deferred = item;
        attached->setWaitingLoader(this);
        return;
    }
    if (reported == Error || reported == Null) {
        failed(attached->errorString());
        return;
    }
    ready(item);
}

// The waiting item wrote its status: Ready swaps it in, Error fails the
// load; Loading or Null keep the wait.
void KeelAnimatedLoader::waitingStatusChanged()
{
    QQuickItem *item = m_deferred;
    auto *attached = attachedOf(item);
    if (!attached)
        return;
    if (attached->status() == Ready) {
        m_deferred = nullptr;
        attached->setWaitingLoader(nullptr);
        ready(item);
    } else if (attached->status() == Error) {
        m_deferred = nullptr;
        failWaiting(item);
    }
}

// Error written while waiting: the waiting item goes; the load fails with
// the item's error string.
void KeelAnimatedLoader::failWaiting(QQuickItem *item)
{
    auto *attached = attachedOf(item);
    const QString message = attached ? attached->errorString() : QString();
    if (attached)
        attached->setWaitingLoader(nullptr);
    item->setParentItem(nullptr);
    item->deleteLater();
    failed(message);
}

// Ready: the status, the item unculled, the swap (itemChanged ...
// animate), then statusChanged and loaded.
void KeelAnimatedLoader::ready(QQuickItem *item)
{
    const bool statusChange = m_status != Ready || !m_errorString.isEmpty();
    m_status = Ready;
    m_errorString.clear();
    setCulled(item, false);
    swap(item);
    m_mayAnimate = true;
    if (statusChange)
        emit statusChanged();
    emit loaded();
}

void KeelAnimatedLoader::releaseIncubator()
{
    // Called from the incubator's own status callback: delete it later. A
    // finished incubator no longer owns its object.
    if (KeelLoaderIncubator *inc = m_incubator) {
        m_incubator = nullptr;
        m_finishedIncubators.append(inc);
        QMetaObject::invokeMethod(this, [this, inc] {
            if (m_finishedIncubators.removeOne(inc))
                delete inc;
        }, Qt::QueuedConnection);
    }
}

void KeelAnimatedLoader::failed(const QString &message)
{
    // Said out loud, as Qt's Loader does: a page that cannot be created is
    // otherwise only a null page further on.
    qWarning().noquote() << "AnimatedLoader:" << m_source.toString() << message;
    releaseIncubator();
    // Error, error(), and when no handler loaded something else meanwhile
    // the current item goes (with the may-animate flag as it is), then
    // statusChanged. No item: nothing to swap, `transitioning` stays.
    m_status = Error;
    m_errorString = message;
    emit error(message);
    // The re-polish: a load a handler requested runs now, so its result
    // decides whether the current item goes.
    runPendingLoad();
    if (m_status != Error || m_errorString != message)
        return;
    m_loadPending = false;
    if (m_item)
        swap(nullptr);
    m_mayAnimate = true;
    emit statusChanged();
}
