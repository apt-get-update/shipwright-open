// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see slideable.h.

#include "slideable.h"

KeelSlideable::KeelSlideable(QQuickItem *parent)
    : QQuickItem(parent)
{
    m_expiry.setSingleShot(true);
    m_expiry.setInterval(0);
    connect(&m_expiry, &QTimer::timeout, this, &KeelSlideable::expire);
}

KeelSlideable::~KeelSlideable() = default;

// The Slide of a page this view handles; a page without a view gets this one.
KeelSlide *KeelSlideable::claim(QQuickItem *item)
{
    KeelSlide *slide = KeelSlide::get(item);
    if (slide && !slide->view())
        slide->setView(this);
    return slide;
}

bool KeelSlideable::pinned(QQuickItem *item) const
{
    if (!item)
        return false;
    if (item == m_current || item == m_alternate)
        return true;
    KeelSlide *slide = KeelSlide::get(item, false);
    return slide && slide->keepAlive();
}

// `a` and `b` were or are current or alternate: set their isExposed.
void KeelSlideable::updateExposed(QQuickItem *a, QQuickItem *b)
{
    bool changed = false;
    for (QQuickItem *item : {a, b}) {
        if (!item)
            continue;
        KeelSlide *slide = KeelSlide::get(item, false);
        if (!slide)
            continue;
        const bool exposed = item == m_current || item == m_alternate;
        if (exposed != slide->isExposed()) {
            slide->setExposed(exposed);
            changed = true;
        }
    }
    if (changed)
        emit exposedChanged();
}

void KeelSlideable::setCurrentItem(QQuickItem *item)
{
    if (item == m_current)
        return;
    QQuickItem *old = m_current;
    m_current = item;
    if (old) {
        if (KeelSlide *slide = KeelSlide::get(old, false))
            slide->setCurrent(false);
    }
    if (item)
        claim(item)->setCurrent(true);
    updateExposed(old, item);
    emit currentItemChanged();
}

void KeelSlideable::setAlternateItem(QQuickItem *item)
{
    if (item == m_alternate)
        return;
    QQuickItem *old = m_alternate;
    m_alternate = item;
    if (item)
        claim(item);
    updateExposed(old, item);
    emit alternateItemChanged();
}

void KeelSlideable::setFlow(KeelSlide::Flow flow)
{
    if (flow == m_flow)
        return;
    m_flow = flow;
    emit flowChanged();
}

void KeelSlideable::setCacheSize(int size)
{
    size = qMax(0, size);
    if (size == m_cacheSize)
        return;
    m_cacheSize = size;
    emit cacheSizeChanged();
    trim();
}

void KeelSlideable::setCacheExpiry(int ms)
{
    ms = qMax(0, ms);
    if (ms == m_expiry.interval())
        return;
    m_expiry.setInterval(ms);
    if (ms == 0)
        m_expiry.stop();
    else if (m_expiry.isActive())
        m_expiry.start();
    emit cacheExpiryChanged();
}

void KeelSlideable::cache(QQuickItem *item)
{
    if (!item)
        return;
    m_cache.removeAll(QPointer<QQuickItem>(item));
    m_cache.removeAll(QPointer<QQuickItem>());
    m_cache.prepend(item);
    claim(item)->setInCache(true);
    trim();
    if (m_expiry.interval() > 0)
        m_expiry.start();
}

void KeelSlideable::drop(QQuickItem *item)
{
    m_cache.removeAll(QPointer<QQuickItem>(item));
    if (KeelSlide *slide = KeelSlide::get(item, false))
        slide->setInCache(false);
}

// Past cacheSize: the least recently used pages that may go leave.
void KeelSlideable::trim()
{
    m_cache.removeAll(QPointer<QQuickItem>());
    for (int i = m_cache.size() - 1; i >= 0 && m_cache.size() > m_cacheSize; --i) {
        QQuickItem *item = m_cache.at(i);
        if (!pinned(item))
            drop(item);
    }
}

void KeelSlideable::expire()
{
    const QList<QPointer<QQuickItem>> cached = m_cache;
    for (const QPointer<QQuickItem> &item : cached) {
        if (item && !pinned(item))
            drop(item);
    }
    m_cache.removeAll(QPointer<QQuickItem>());
}
