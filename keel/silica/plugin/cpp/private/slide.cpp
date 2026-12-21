// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see slide.h.

#include "slide.h"
#include "slideable.h"

#include <QtQml/qqml.h>

KeelSlide::KeelSlide(QObject *object)
    : QObject(object)
{
    // While it has a view, offset follows the page along the view's flow
    // axis: x for 0/180, y for 90/270. Size changes do nothing.
    if (auto *item = qobject_cast<QQuickItem *>(object)) {
        connect(item, &QQuickItem::xChanged, this, [this, item] {
            if (m_view && (m_view->flow() == LeftToRight || m_view->flow() == RightToLeft))
                setOffset(item->x());
        });
        connect(item, &QQuickItem::yChanged, this, [this, item] {
            if (m_view && (m_view->flow() == TopToBottom || m_view->flow() == BottomToTop))
                setOffset(item->y());
        });
    }
}

KeelSlide *KeelSlide::qmlAttachedProperties(QObject *object)
{
    return new KeelSlide(object);
}

KeelSlide *KeelSlide::get(QObject *item, bool create)
{
    if (!item)
        return nullptr;
    return qobject_cast<KeelSlide *>(qmlAttachedPropertiesObject<KeelSlide>(item, create));
}

KeelSlideable *KeelSlide::view() const
{
    return m_view;
}

void KeelSlide::setView(KeelSlideable *view)
{
    if (view == m_view)
        return;
    m_view = view;
    emit viewChanged();
}

void KeelSlide::setBackward(QQuickItem *item)
{
    if (item == m_backward)
        return;
    m_backward = item;
    if (!m_firstPinned && m_first != !item) {
        m_first = !item;
        emit firstItemChanged();
    }
    emit backwardItemChanged();
}

void KeelSlide::setForward(QQuickItem *item)
{
    if (item == m_forward)
        return;
    m_forward = item;
    if (!m_lastPinned && m_last != !item) {
        m_last = !item;
        emit lastItemChanged();
    }
    emit forwardItemChanged();
}

void KeelSlide::setOffset(qreal offset)
{
    if (offset == m_offset)
        return;
    m_offset = offset;
    emit offsetChanged();
}

void KeelSlide::setFirst(bool first)
{
    m_firstPinned = true;
    if (first == m_first)
        return;
    m_first = first;
    emit firstItemChanged();
}

void KeelSlide::setLast(bool last)
{
    m_lastPinned = true;
    if (last == m_last)
        return;
    m_last = last;
    emit lastItemChanged();
}

void KeelSlide::setKeepAlive(bool keepAlive)
{
    if (keepAlive == m_keepAlive)
        return;
    m_keepAlive = keepAlive;
    emit keepAliveChanged();
}

void KeelSlide::setCurrent(bool current)
{
    m_current = current;
}

void KeelSlide::setExposed(bool exposed)
{
    if (exposed == m_exposed)
        return;
    m_exposed = exposed;
    emit exposedChanged();
}

void KeelSlide::setInCache(bool inCache)
{
    if (inCache == m_inCache)
        return;
    m_inCache = inCache;
    emit inCacheChanged();
}

void KeelSlide::setAlternate(bool alternate)
{
    m_alternate = alternate;
}
