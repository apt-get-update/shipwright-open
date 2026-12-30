// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ButtonLayout, as in Silica: rows of Buttons, balanced and centred.
//   - rowSpacing and columnSpacing are Theme.paddingLarge and preferredWidth
//     Theme.buttonWidthSmall until set; the implicit width is the parent's.
//   - Only the visible children that are Buttons (__silica_button) are laid
//     out; any other child keeps its own place.
//   - A button is as wide as its implicit width, raised to the next of
//     Theme's button widths (above Large as it is), and at least
//     preferredWidth. The buttons of a row are as wide as its widest, and so
//     are those of neighbouring rows with the same number of buttons.
//   - A row has the layout's width less the page margins to fill. The rows
//     are balanced: the shortest full row that fits sets how many buttons go
//     in each, lowered until it divides their number (three buttons where two
//     fit: three rows of one). The attached newLine starts a row; the buttons
//     from one newLine to the next are balanced by themselves.
//   - preferredWidth at Theme.buttonWidthExtraSmall makes that the buttons'
//     own preferred width too. Three such buttons that do not fit in one row:
//     the second alone on top, at least Theme.buttonWidthSmall wide, the
//     first and the third below it.
//   - Buttons with an icon above each other have their contents at the left,
//     so that the icons line up.
// C++ because the attached property needs QML_ATTACHED.
#ifndef KEEL_BUTTONLAYOUT_H
#define KEEL_BUTTONLAYOUT_H

#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class KeelButtonLayoutAttached : public QObject
{
    Q_OBJECT
    QML_ANONYMOUS
    Q_PROPERTY(bool newLine READ newLine WRITE setNewLine NOTIFY newLineChanged)
public:
    using QObject::QObject;
    bool newLine() const { return m_newLine; }
    void setNewLine(bool v);
signals:
    void newLineChanged();
private:
    bool m_newLine = false;
};

class KeelButtonLayout : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ButtonLayout)
    QML_ATTACHED(KeelButtonLayoutAttached)
    Q_PROPERTY(qreal columnSpacing READ columnSpacing WRITE setColumnSpacing NOTIFY columnSpacingChanged)
    Q_PROPERTY(qreal rowSpacing READ rowSpacing WRITE setRowSpacing NOTIFY rowSpacingChanged)
    Q_PROPERTY(qreal preferredWidth READ preferredWidth WRITE setPreferredWidth NOTIFY preferredWidthChanged)

public:
    explicit KeelButtonLayout(QQuickItem *parent = nullptr);
    static KeelButtonLayoutAttached *qmlAttachedProperties(QObject *object);

    qreal columnSpacing() const { return m_columnSpacing; }
    void setColumnSpacing(qreal v);
    qreal rowSpacing() const { return m_rowSpacing; }
    void setRowSpacing(qreal v);
    qreal preferredWidth() const { return m_preferredWidth; }
    void setPreferredWidth(qreal v);

    Q_INVOKABLE void relayout();

signals:
    void columnSpacingChanged();
    void rowSpacingChanged();
    void preferredWidthChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void componentComplete() override;

private slots:
    void scheduleRelayout();
    void updateImplicitWidth();

private:
    struct Button
    {
        QQuickItem *item;
        qreal width;
        bool newLine;
    };
    using Row = QList<Button>;

    QList<Button> buttons();
    QList<Row> rows(const QList<Button> &buttons, qreal room) const;
    void alignContents(const QList<Row> &rows);

    QMetaObject::Connection m_parentWidth;
    bool m_pending = false;
    bool m_inLayout = false;
    bool m_extraSmall = false; // the buttons were given ExtraSmall
    qreal m_columnSpacing = -1;
    qreal m_rowSpacing = -1;
    qreal m_preferredWidth = -1;
};

#endif
