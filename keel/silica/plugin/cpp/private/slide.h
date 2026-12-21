// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Slide (Sailfish.Silica.private 1.0, not creatable): the slide state of one
// page of a sliding view (a SlideableBase, slideable.h). Clean-room, from
// Keel's Silica spec (design/silica-spec/1-page-stack.adoc, "Slide"); Silica's
// Slide is native and closed, and its 1.2.156 BSD QML does not use it.
//
// What it holds: the owning `view` (written as `_view`), the `backward` and
// `forward` neighbour items, the page's `offset` along the flow axis (written
// as `_offset`; the QML transition animates `_offset`), the flags isCurrent,
// isExposed, isFirst, isLast, inCache and keepAlive, and `_object`, the page
// it belongs to. It has no methods: `remove` and `cleanup` are signals a view
// emits to ask the QML to remove or clean up the page. Flow holds the slide
// directions as angles in degrees, Direction a signed step.
//
// A page reaches its Slide as an attached object (Slide.view, Slide.offset,
// ...); `_object` is the Slide itself. Defaults: isFirst, isLast and inCache
// true, the rest false or null. Setting `backward` (`forward`) also sets
// isFirst = no backward (isLast = no forward), until isFirst (isLast) is
// written. The view keeps isCurrent, isExposed (current or the view's
// alternate item) and inCache (false only once the view evicts the page).
// Only the view's eviction emits remove(); nothing in C++ emits cleanup() or
// transitionItemChanged(). While the Slide has a view, `offset` follows the
// page's x (flow 0/180) or y (flow 90/270) on every move.
#ifndef KEEL_SLIDE_H
#define KEEL_SLIDE_H

#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelSlideable;
Q_MOC_INCLUDE("slideable.h")

class KeelSlide : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Slide)
    QML_UNCREATABLE("Slide is the slide state of a page")
    QML_ATTACHED(KeelSlide)
    Q_PROPERTY(KeelSlideable *view READ view NOTIFY viewChanged)
    Q_PROPERTY(KeelSlideable *_view READ view WRITE setView NOTIFY viewChanged)
    Q_PROPERTY(QQuickItem *backward READ backward WRITE setBackward NOTIFY backwardItemChanged)
    Q_PROPERTY(QQuickItem *forward READ forward WRITE setForward NOTIFY forwardItemChanged)
    Q_PROPERTY(qreal offset READ offset NOTIFY offsetChanged)
    Q_PROPERTY(qreal _offset READ offset WRITE setOffset NOTIFY offsetChanged)
    Q_PROPERTY(bool isCurrent READ isCurrent NOTIFY currentItemChanged)
    Q_PROPERTY(bool isExposed READ isExposed NOTIFY exposedChanged)
    Q_PROPERTY(bool isFirst READ isFirst WRITE setFirst NOTIFY firstItemChanged)
    Q_PROPERTY(bool isLast READ isLast WRITE setLast NOTIFY lastItemChanged)
    Q_PROPERTY(bool inCache READ inCache NOTIFY inCacheChanged)
    Q_PROPERTY(bool keepAlive READ keepAlive WRITE setKeepAlive NOTIFY keepAliveChanged)
    Q_PROPERTY(QObject *_object READ object CONSTANT)

public:
    enum Flow { LeftToRight = 0, RightToLeft = 180, TopToBottom = 90, BottomToTop = 270 };
    Q_ENUM(Flow)
    enum Direction { NoDirection = 0, Forward = 1, Backward = -1 };
    Q_ENUM(Direction)

    explicit KeelSlide(QObject *object);

    static KeelSlide *qmlAttachedProperties(QObject *object);
    // The Slide of `item`, made when `create`.
    static KeelSlide *get(QObject *item, bool create = true);

    KeelSlideable *view() const;
    void setView(KeelSlideable *view);
    QQuickItem *backward() const { return m_backward; }
    void setBackward(QQuickItem *item);
    QQuickItem *forward() const { return m_forward; }
    void setForward(QQuickItem *item);
    qreal offset() const { return m_offset; }
    void setOffset(qreal offset);
    bool isCurrent() const { return m_current; }
    bool isExposed() const { return m_exposed; }
    bool isFirst() const { return m_first; }
    void setFirst(bool first);
    bool isLast() const { return m_last; }
    void setLast(bool last);
    bool inCache() const { return m_inCache; }
    bool keepAlive() const { return m_keepAlive; }
    void setKeepAlive(bool keepAlive);
    QObject *object() const { return const_cast<KeelSlide *>(this); }

    // Kept by the view (read-only in QML). setCurrent() and setAlternate()
    // only store: the view emits currentItemChanged() where it belongs.
    void setCurrent(bool current);
    void setExposed(bool exposed);
    void setInCache(bool inCache);
    bool isAlternate() const { return m_alternate; }
    void setAlternate(bool alternate);

signals:
    void viewChanged();
    void backwardItemChanged();
    void forwardItemChanged();
    void offsetChanged();
    void currentItemChanged();
    void exposedChanged();
    void firstItemChanged();
    void lastItemChanged();
    void transitionItemChanged();
    void inCacheChanged();
    void keepAliveChanged();
    void remove();
    void cleanup();

private:
    QPointer<KeelSlideable> m_view;
    QPointer<QQuickItem> m_backward;
    QPointer<QQuickItem> m_forward;
    qreal m_offset = 0;
    bool m_current = false;
    bool m_exposed = false;
    bool m_first = true;
    bool m_last = true;
    bool m_firstPinned = false;
    bool m_lastPinned = false;
    bool m_alternate = false;
    bool m_inCache = true;
    bool m_keepAlive = false;
};

#endif // KEEL_SLIDE_H
