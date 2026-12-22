// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// SlideableBase (Sailfish.Silica.private 1.0): a sliding container's state,
// the current page, the alternate page (the one being slid to or from) and
// a cache of pages. Clean-room, from Keel's Silica spec
// (design/silica-spec/1-page-stack.adoc, "Slideable (SlideableBase)");
// Silica's Slideable is native and closed, and its 1.2.156 BSD QML does not
// use it. The slide transition itself is the QML's (it animates each page's
// Slide._offset).
//
//  - setting currentItem: the old current's Slide stops being current
//    (isExposed = alternate, then its currentItemChanged); the new one's
//    Slide gets this view as `_view` (whatever it was), `offset` = the
//    item's x (flow 0/180) or y (flow 90/270), is cached, then becomes
//    current and exposed (then its currentItemChanged); last the view's
//    currentItemChanged;
//  - `_alternateItem` (alternateItem is read-only): the old alternate's
//    Slide: isExposed = isCurrent; a new one: view and offset as above,
//    cached, exposed, and the expiry timer stops; a null alternate
//    (re)starts it with cacheExpiry ms. Last alternateItemChanged;
//  - flow (a Slide.Flow) re-mirrors the alternate's and the current's offset;
//  - cache(item) moves the item first in the cache (most recently used),
//    sets its Slide.inCache, and when there is no alternate item and the
//    timer is not running starts the expiry timer. It sets neither the
//    Slide's view nor the alternate item;
//  - eviction runs only when the expiry timer fires (cacheExpiry 0 = at the
//    next turn of the event loop): the first cacheSize entries (most recent
//    first) stay, and so do the current and the alternate page; every other
//    one leaves the cache: its Slide emits remove(), then inCache goes false
//    (inCacheChanged). keepAlive is the QML's business;
//  - defaults: cacheSize 3, cacheExpiry 0, flow LeftToRight;
//  - it is a Silica Control (SilicaControlBase, silicaitems.h): a focus
//    scope with a palette, its `highlighted` starts set and it passes its
//    highlight down;
//  - exposedChanged() and createAdjacentItem(item, direction) are signals
//    for the QML; this C++ never emits them.
#ifndef KEEL_SLIDEABLE_H
#define KEEL_SLIDEABLE_H

#include "silicaitems.h"
#include "slide.h"

#include <QList>
#include <QPointer>
#include <QQuickItem>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class KeelSlideable : public KeelSilicaControl
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SlideableBase)
    Q_CLASSINFO("DefaultProperty", "data")
    Q_PROPERTY(QQuickItem *currentItem READ currentItem WRITE setCurrentItem NOTIFY currentItemChanged)
    Q_PROPERTY(QQuickItem *alternateItem READ alternateItem NOTIFY alternateItemChanged)
    Q_PROPERTY(QQuickItem *_alternateItem READ alternateItem WRITE setAlternateItem NOTIFY alternateItemChanged)
    Q_PROPERTY(KeelSlide::Flow flow READ flow WRITE setFlow NOTIFY flowChanged)
    Q_PROPERTY(int cacheSize READ cacheSize WRITE setCacheSize NOTIFY cacheSizeChanged)
    Q_PROPERTY(int cacheExpiry READ cacheExpiry WRITE setCacheExpiry NOTIFY cacheExpiryChanged)

public:
    explicit KeelSlideable(QQuickItem *parent = nullptr);
    ~KeelSlideable() override;

    QQuickItem *currentItem() const { return m_current; }
    void setCurrentItem(QQuickItem *item);
    QQuickItem *alternateItem() const { return m_alternate; }
    void setAlternateItem(QQuickItem *item);
    KeelSlide::Flow flow() const { return m_flow; }
    void setFlow(KeelSlide::Flow flow);
    int cacheSize() const { return m_cacheSize; }
    void setCacheSize(int size);
    int cacheExpiry() const { return m_cacheExpiry; }
    void setCacheExpiry(int ms);

    Q_INVOKABLE void cache(QQuickItem *item);

signals:
    void currentItemChanged();
    void alternateItemChanged();
    void exposedChanged();
    void flowChanged();
    void cacheSizeChanged();
    void cacheExpiryChanged();
    void createAdjacentItem(QQuickItem *item, int direction);

private:
    KeelSlide *adopt(QQuickItem *item);
    void mirrorOffset(QQuickItem *item);
    void expire();

    QPointer<QQuickItem> m_current;
    QPointer<QQuickItem> m_alternate;
    KeelSlide::Flow m_flow = KeelSlide::LeftToRight;
    int m_cacheSize = 3;
    int m_cacheExpiry = 0;
    // Most recently used first.
    QList<QPointer<QQuickItem>> m_cache;
    QTimer m_expiry;
};

#endif // KEEL_SLIDEABLE_H
