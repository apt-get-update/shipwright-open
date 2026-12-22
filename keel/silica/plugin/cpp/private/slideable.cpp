// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see slideable.h.

#include "slideable.h"

KeelSlideable::KeelSlideable(QQuickItem *parent)
    : KeelSilicaControl(parent)
{
    m_expiry.setSingleShot(true);
    connect(&m_expiry, &QTimer::timeout, this, &KeelSlideable::expire);
}

KeelSlideable::~KeelSlideable() = default;

// The item's offset along the flow axis, from its position.
void KeelSlideable::mirrorOffset(QQuickItem *item)
{
    if (!item)
        return;
    const bool vertical = m_flow == KeelSlide::TopToBottom || m_flow == KeelSlide::BottomToTop;
    KeelSlide::get(item)->setOffset(vertical ? item->y() : item->x());
}

// A page this view shows (current or alternate): its Slide gets this view
// and its offset, and it is cached.
KeelSlide *KeelSlideable::adopt(QQuickItem *item)
{
    KeelSlide *slide = KeelSlide::get(item);
    slide->setView(this);
    mirrorOffset(item);
    cache(item);
    return slide;
}

void KeelSlideable::setCurrentItem(QQuickItem *item)
{
    if (item == m_current)
        return;
    if (m_current) {
        KeelSlide *old = KeelSlide::get(m_current, false);
        if (old && old->isCurrent()) {
            old->setCurrent(false);
            old->setExposed(old->isAlternate());
            emit old->currentItemChanged();
        }
    }
    m_current = item;
    if (item) {
        KeelSlide *slide = adopt(item);
        if (!slide->isCurrent()) {
            slide->setCurrent(true);
            slide->setExposed(true);
            emit slide->currentItemChanged();
        }
    }
    emit currentItemChanged();
}

void KeelSlideable::setAlternateItem(QQuickItem *item)
{
    if (item == m_alternate)
        return;
    if (m_alternate) {
        if (KeelSlide *old = KeelSlide::get(m_alternate, false)) {
            old->setAlternate(false);
            old->setExposed(old->isCurrent());
        }
    }
    m_alternate = item;
    if (item) {
        KeelSlide *slide = adopt(item);
        slide->setAlternate(true);
        slide->setExposed(true);
        m_expiry.stop();
    } else {
        m_expiry.start(qMax(0, m_cacheExpiry));
    }
    emit alternateItemChanged();
}

void KeelSlideable::setFlow(KeelSlide::Flow flow)
{
    if (flow == m_flow)
        return;
    m_flow = flow;
    mirrorOffset(m_alternate);
    mirrorOffset(m_current);
    emit flowChanged();
}

void KeelSlideable::setCacheSize(int size)
{
    if (size == m_cacheSize)
        return;
    m_cacheSize = size;
    emit cacheSizeChanged();
}

void KeelSlideable::setCacheExpiry(int ms)
{
    if (ms == m_cacheExpiry)
        return;
    m_cacheExpiry = ms;
    if (m_expiry.isActive())
        m_expiry.start(qMax(0, m_cacheExpiry));
    emit cacheExpiryChanged();
}

void KeelSlideable::cache(QQuickItem *item)
{
    if (!item)
        return;
    m_cache.removeAll(QPointer<QQuickItem>(item));
    m_cache.prepend(item);
    KeelSlide *slide = KeelSlide::get(item);
    slide->setInCache(true);
    if (!m_alternate && !m_expiry.isActive())
        m_expiry.start(qMax(0, m_cacheExpiry));
}

void KeelSlideable::expire()
{
    m_expiry.stop();
    const QList<QPointer<QQuickItem>> cached = m_cache;
    m_cache.clear();
    int i = 0;
    for (const QPointer<QQuickItem> &item : cached) {
        if (!item)
            continue;
        KeelSlide *slide = KeelSlide::get(item, false);
        if (i++ < m_cacheSize || !slide || slide->isCurrent() || slide->isAlternate()) {
            m_cache.append(item);
            continue;
        }
        if (slide->inCache()) {
            emit slide->remove();
            slide->setInCache(false);
        }
    }
}
