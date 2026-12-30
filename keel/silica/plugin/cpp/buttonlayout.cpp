// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

#include "buttonlayout.h"
#include "keeltheme.h"

#include <QQmlEngine>
#include <QTimer>
#include <QUrl>
#include <QtMath>

void KeelButtonLayoutAttached::setNewLine(bool v)
{
    if (v == m_newLine)
        return;
    m_newLine = v;
    emit newLineChanged();
    if (auto *item = qobject_cast<QQuickItem *>(parent()))
        if (auto *layout = qobject_cast<KeelButtonLayout *>(item->parentItem()))
            layout->relayout();
}

KeelButtonLayout::KeelButtonLayout(QQuickItem *parent)
    : QQuickItem(parent)
{
}

KeelButtonLayoutAttached *KeelButtonLayout::qmlAttachedProperties(QObject *object)
{
    return new KeelButtonLayoutAttached(object);
}

void KeelButtonLayout::setColumnSpacing(qreal v)
{
    if (qFuzzyCompare(v, m_columnSpacing))
        return;
    m_columnSpacing = v;
    emit columnSpacingChanged();
    scheduleRelayout();
}

void KeelButtonLayout::setRowSpacing(qreal v)
{
    if (qFuzzyCompare(v, m_rowSpacing))
        return;
    m_rowSpacing = v;
    emit rowSpacingChanged();
    scheduleRelayout();
}

void KeelButtonLayout::setPreferredWidth(qreal v)
{
    if (qFuzzyCompare(v, m_preferredWidth))
        return;
    m_preferredWidth = v;
    emit preferredWidthChanged();
    scheduleRelayout();
}

void KeelButtonLayout::itemChange(ItemChange change, const ItemChangeData &data)
{
    if (change == ItemChildAddedChange && data.item) {
        QQuickItem *child = data.item;
        connect(child, &QQuickItem::visibleChanged, this, &KeelButtonLayout::scheduleRelayout);
        connect(child, &QQuickItem::implicitWidthChanged, this, &KeelButtonLayout::scheduleRelayout);
        connect(child, &QQuickItem::implicitHeightChanged, this, &KeelButtonLayout::scheduleRelayout);
        scheduleRelayout();
    } else if (change == ItemChildRemovedChange && data.item) {
        disconnect(data.item, nullptr, this, nullptr);
        scheduleRelayout();
    } else if (change == ItemParentHasChanged) {
        disconnect(m_parentWidth);
        if (data.item)
            m_parentWidth = connect(data.item, &QQuickItem::widthChanged, this, &KeelButtonLayout::updateImplicitWidth);
        updateImplicitWidth();
    }
    QQuickItem::itemChange(change, data);
}

void KeelButtonLayout::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (!qFuzzyCompare(newGeometry.width(), oldGeometry.width()))
        scheduleRelayout();
}

void KeelButtonLayout::updateImplicitWidth()
{
    if (parentItem())
        setImplicitWidth(parentItem()->width());
}

void KeelButtonLayout::componentComplete()
{
    QQuickItem::componentComplete();
    if (m_columnSpacing < 0)
        setColumnSpacing(keel::themeValue(this, "paddingLarge", 24));
    if (m_rowSpacing < 0)
        setRowSpacing(keel::themeValue(this, "paddingLarge", 24));
    if (m_preferredWidth < 0)
        setPreferredWidth(keel::themeValue(this, "buttonWidthSmall", 234));
    relayout();
}

void KeelButtonLayout::scheduleRelayout()
{
    if (m_pending || !isComponentComplete())
        return;
    m_pending = true;
    QTimer::singleShot(0, this, [this]() {
        m_pending = false;
        relayout();
    });
}

static bool itemNewLine(QQuickItem *item)
{
    auto *a = qobject_cast<KeelButtonLayoutAttached *>(qmlAttachedPropertiesObject<KeelButtonLayout>(item, false));
    return a && a->newLine();
}

// The buttons to lay out, each with the width it wants.
QList<KeelButtonLayout::Button> KeelButtonLayout::buttons()
{
    const qreal extraSmallWidth = keel::themeValue(this, "buttonWidthExtraSmall", 148);
    const qreal smallWidth = keel::themeValue(this, "buttonWidthSmall", 234);
    const qreal named[] = { extraSmallWidth, smallWidth, keel::themeValue(this, "buttonWidthMedium", 292),
                            keel::themeValue(this, "buttonWidthLarge", 444) };
    const bool extraSmall = qFuzzyCompare(m_preferredWidth, extraSmallWidth);

    QList<Button> out;
    const auto children = childItems();
    for (QQuickItem *c : children) {
        if (c->metaObject()->indexOfProperty("__silica_button") < 0)
            continue;
        // Button's own default; back to it when preferredWidth changes.
        if (extraSmall || m_extraSmall)
            c->setProperty("_implicitPreferredWidth", extraSmall ? extraSmallWidth : smallWidth);
        if (!c->isVisible())
            continue;
        qreal width = c->implicitWidth();
        for (const qreal size : named) {
            if (width <= size) {
                width = size;
                break;
            }
        }
        out.append({ c, qMax(width, m_preferredWidth), itemNewLine(c) });
    }
    m_extraSmall = extraSmall;
    return out;
}

static bool fits(int count, qreal width, qreal spacing, qreal room)
{
    return count * width + (count - 1) * spacing <= room + 0.01;
}

QList<KeelButtonLayout::Row> KeelButtonLayout::rows(const QList<Button> &buttons, qreal room) const
{
    const qreal spacing = qMax<qreal>(0, m_columnSpacing);
    const int count = static_cast<int>(buttons.size());
    QList<Row> out;
    for (int begin = 0; begin < count;) {
        int end = begin + 1;
        while (end < count && !buttons.at(end).newLine)
            ++end;
        const int total = end - begin;

        // The shortest full row, when the buttons go in one after the other.
        int perRow = total;
        int length = 0;
        qreal widest = 0;
        for (int i = begin; i < end; ++i) {
            const qreal width = buttons.at(i).width;
            if (length > 0 && !fits(length + 1, qMax(widest, width), spacing, room)) {
                perRow = qMin(perRow, length);
                length = 0;
                widest = 0;
            }
            ++length;
            widest = qMax(widest, width);
        }

        if (m_extraSmall && total == 3 && count == 3 && perRow < 3
            && fits(2, qMax(buttons.at(0).width, buttons.at(2).width), spacing, room)) {
            Button top = buttons.at(1);
            top.width = qMax(top.width, keel::themeValue(this, "buttonWidthSmall", 234));
            return { { top }, { buttons.at(0), buttons.at(2) } };
        }

        while (total % perRow)
            --perRow;
        for (int i = begin; i < end; i += perRow)
            out.append(buttons.mid(i, perRow));
        begin = end;
    }
    return out;
}

// The contents of buttons with an icon, one above the other, start at the
// left instead of the middle (Button.qml's contentRow).
void KeelButtonLayout::alignContents(const QList<Row> &rows)
{
    const auto hasIcon = [this](const Button &button) {
        QObject *icon = button.item->property("icon").value<QObject *>();
        if (!icon || icon->metaObject()->indexOfSignal("sourceChanged(QUrl)") < 0)
            return false;
        connect(icon, SIGNAL(sourceChanged(QUrl)), this, SLOT(scheduleRelayout()), Qt::UniqueConnection);
        return !icon->property("source").toUrl().isEmpty();
    };
    for (int r = 0; r < rows.size(); ++r) {
        const Row &row = rows.at(r);
        for (int column = 0; column < row.size(); ++column) {
            const auto iconBeside = [&](int other) {
                return other >= 0 && other < rows.size() && rows.at(other).size() == row.size()
                    && hasIcon(rows.at(other).at(column));
            };
            const bool left = hasIcon(row.at(column)) && (iconBeside(r - 1) || iconBeside(r + 1));
            QQuickItem *content = row.at(column).item->findChild<QQuickItem *>(QStringLiteral("contentRow"));
            if (!content || content->property("alignLeft").toBool() == left)
                continue;
            content->setProperty("alignLeft", left);
            // Button counts this much on each side of its contents.
            if (left)
                content->setX(keel::themeValue(this, "paddingMedium", 12));
        }
    }
}

void KeelButtonLayout::relayout()
{
    if (m_inLayout)
        return;
    m_inLayout = true;
    const qreal columnSpacing = qMax<qreal>(0, m_columnSpacing);
    const qreal rowSpacing = qMax<qreal>(0, m_rowSpacing);
    const qreal available = width();
    const qreal room = available - 2 * keel::themeValue(this, "horizontalPageMargin", 48);

    const QList<Row> all = rows(buttons(), room);
    QList<qreal> rowWidths;
    for (const Row &row : all) {
        qreal widest = 0;
        for (const Button &button : row)
            widest = qMax(widest, button.width);
        rowWidths.append(widest);
    }
    // Neighbouring rows with the same number of buttons share one width.
    for (int i = 0; i < all.size();) {
        int j = i;
        qreal w = 0;
        while (j < all.size() && all.at(j).size() == all.at(i).size())
            w = qMax(w, rowWidths.at(j++));
        for (int k = i; k < j; ++k)
            rowWidths[k] = w;
        i = j;
    }

    qreal y = 0;
    for (int r = 0; r < all.size(); ++r) {
        const Row &row = all.at(r);
        const qreal bw = available > 0 ? qMin(rowWidths.at(r), available) : rowWidths.at(r);
        const qreal total = row.size() * bw + (row.size() - 1) * columnSpacing;
        const qreal left = (available - total) / 2;
        qreal rowHeight = 0;
        for (int column = 0; column < row.size(); ++column) {
            QQuickItem *item = row.at(column).item;
            item->setWidth(bw);
            item->setX(qRound(left + column * (bw + columnSpacing)));
            item->setY(qRound(y));
            rowHeight = qMax(rowHeight, item->height() > 0 ? item->height() : item->implicitHeight());
        }
        y += rowHeight + (r + 1 < all.size() ? rowSpacing : 0);
    }
    alignContents(all);
    setImplicitHeight(y);
    m_inLayout = false;
}
