// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see windowitem.h.

#include "windowitem.h"

KeelWindowItem::KeelWindowItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFiltersChildMouseEvents(true);
    // No touch: Qt Quick then offers the filter the mouse it makes from a
    // touch, not the touch event.
    setAcceptTouchEvents(false);
}

KeelWindowItem *KeelWindowItem::of(const QQuickItem *item)
{
    for (QQuickItem *p = item ? item->parentItem() : nullptr; p; p = p->parentItem()) {
        if (auto *w = qobject_cast<KeelWindowItem *>(p))
            return w;
    }
    return nullptr;
}

void KeelWindowItem::addChildMouseFilter(QObject *filter)
{
    if (filter && !m_filters.contains(filter))
        m_filters.append(filter);
}

void KeelWindowItem::removeChildMouseFilter(QObject *filter)
{
    m_filters.removeAll(filter);
}

bool KeelWindowItem::childMouseEventFilter(QQuickItem *item, QEvent *event)
{
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonRelease:
    case QEvent::MouseMove:
    case QEvent::UngrabMouse: {
        m_filters.removeAll(nullptr);
        // A filter may leave the list while it looks at the event.
        const QList<QPointer<QObject>> filters = m_filters;
        for (const QPointer<QObject> &filter : filters) {
            if (filter)
                filter->eventFilter(item, event);
        }
        break;
    }
    default:
        break;
    }
    return false;
}
