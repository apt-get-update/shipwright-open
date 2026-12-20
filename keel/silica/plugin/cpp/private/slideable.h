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
//  - currentItem (read/write) and alternateItem (read-only; the QML writes
//    `_alternateItem`) keep each page's Slide: `view`, `isCurrent`, and
//    `isExposed` (current or alternate). exposedChanged() is emitted when
//    the exposed pages change;
//  - flow is a Slide.Flow (default LeftToRight);
//  - cache(item) puts the item first in the cache (most recently used),
//    sets its Slide.inCache and (re)starts the cacheExpiry timer;
//  - cacheSize bounds the cached pages: past it, the least recently used
//    one that is neither current, alternate nor keepAlive leaves the cache
//    (Slide.inCache false). When the cacheExpiry timer fires (milliseconds,
//    0 = never), every cached page that is neither current, alternate nor
//    keepAlive leaves the cache;
//  - createAdjacentItem(item, direction) is a signal a view emits to ask the
//    QML for the page next to `item` in `direction` (Slide.Direction).
//
// Not in the spec, so not done: when createAdjacentItem, Slide.remove,
// Slide.cleanup and Slide.transitionItemChanged are emitted (the type has the
// signals, the QML that drives it emits them), whether leaving the cache
// asks for the page's removal, and the native defaults of cacheSize and
// cacheExpiry (Keel: 5 and 0).
#ifndef KEEL_SLIDEABLE_H
#define KEEL_SLIDEABLE_H

#include "slide.h"

#include <QList>
#include <QPointer>
#include <QQuickItem>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class KeelSlideable : public QQuickItem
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
    int cacheExpiry() const { return m_expiry.interval(); }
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
    KeelSlide *claim(QQuickItem *item);
    bool pinned(QQuickItem *item) const;
    void updateExposed(QQuickItem *a, QQuickItem *b);
    void trim();
    void expire();
    void drop(QQuickItem *item);

    QPointer<QQuickItem> m_current;
    QPointer<QQuickItem> m_alternate;
    KeelSlide::Flow m_flow = KeelSlide::LeftToRight;
    int m_cacheSize = 5;
    // Most recently used first.
    QList<QPointer<QQuickItem>> m_cache;
    QTimer m_expiry;
};

#endif // KEEL_SLIDEABLE_H
