// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

#include "enterkey.h"

#include <QGuiApplication>
#include <QInputMethod>
#include <QJSValue>
#include <QHash>
#include <QKeyEvent>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlInfo>
#include <QQmlProperty>
#include <QQuickItem>
#include <QTimer>

KeelEnterKeyAttached::KeelEnterKeyAttached(QObject *parent)
    : QObject(parent)
{
    if (!findEditor()) {
        // An editor declared after the attachee exists once it is complete.
        QTimer::singleShot(0, this, [this] {
            if (!findEditor())
                qmlWarning(this->parent()) << "EnterKey used on non-text-component, might not function properly";
            writeExtensions();
            updateInputMethod();
        });
    } else {
        // Again once complete: the editor's own map is initialised after
        // the attachee's values were set.
        QTimer::singleShot(0, this, [this] {
            writeExtensions();
            updateInputMethod();
        });
    }
}

static bool isTextEditor(QObject *object)
{
    const QByteArrayView name(object->metaObject()->className());
    return name.contains("TextInput") || name.contains("TextEdit");
}

// The editor: a child named "textEditor" (Silica's TextField and TextArea),
// else the attachee itself or its first TextInput/TextEdit child item.
QObject *KeelEnterKeyAttached::findEditor()
{
    QObject *p = parent();
    QObject *editor = p ? p->findChild<QObject *>(QStringLiteral("textEditor")) : nullptr;
    if (!editor && p && isTextEditor(p))
        editor = p;
    if (!editor) {
        if (auto *item = qobject_cast<QQuickItem *>(p)) {
            const QList<QQuickItem *> children = item->childItems();
            for (QQuickItem *child : children) {
                if (isTextEditor(child)) {
                    editor = child;
                    break;
                }
            }
        }
    }
    if (editor && m_enabled)
        editor->installEventFilter(this);
    m_editor = editor;
    return editor;
}

// The configuration lives in the editor's input-method extensions, the map
// the keyboard reads; an active editor makes the keyboard re-read it.
void KeelEnterKeyAttached::writeExtension(const QString &key, const QVariant &value)
{
    if (!m_editor)
        return;
    QVariant current = m_editor->property("__inputMethodExtensions");
    if (current.metaType() == QMetaType::fromType<QJSValue>())
        current = current.value<QJSValue>().toVariant();
    QVariantMap map = current.toMap();
    map.insert(key, value);
    m_editor->setProperty("__inputMethodExtensions", map);
    if (m_editor->property("activeFocus").toBool())
        QGuiApplication::inputMethod()->update(Qt::ImPlatformData);
}

// Values set before the editor was found.
void KeelEnterKeyAttached::writeExtensions()
{
    if (!m_iconSource.isEmpty())
        writeExtension(QStringLiteral("enterKeyIconSource"), m_iconSource);
    if (!m_text.isEmpty())
        writeExtension(QStringLiteral("enterKeyText"), m_text);
    if (!m_enabled)
        writeExtension(QStringLiteral("enterKeyEnabled"), m_enabled);
    if (m_highlighted)
        writeExtension(QStringLiteral("enterKeyHighlighted"), m_highlighted);
}

// Emits clicked() on the release of Return/Enter and never consumes the
// key: the editor still gets it (a TextInput emits accepted() and a TextEdit
// adds a new line on the press, before clicked()).
bool KeelEnterKeyAttached::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_editor || event->type() != QEvent::KeyRelease || !m_enabled)
        return false;
    auto *ke = static_cast<QKeyEvent *>(event);
    if (ke->key() == Qt::Key_Return || ke->key() == Qt::Key_Enter)
        emit clicked();
    return false;
}

void KeelEnterKeyAttached::setEnabled(bool v)
{
    if (v == m_enabled)
        return;
    m_enabled = v;
    if (m_editor) {
        if (v)
            m_editor->installEventFilter(this);
        else
            m_editor->removeEventFilter(this);
    }
    writeExtension(QStringLiteral("enterKeyEnabled"), m_enabled);
    emit enabledChanged();
    updateInputMethod();
}

void KeelEnterKeyAttached::setHighlighted(bool v)
{
    if (v == m_highlighted)
        return;
    m_highlighted = v;
    writeExtension(QStringLiteral("enterKeyHighlighted"), m_highlighted);
    emit highlightedChanged();
    updateInputMethod();
}

void KeelEnterKeyAttached::setIconSource(const QUrl &v)
{
    if (v == m_iconSource)
        return;
    m_iconSource = v;
    writeExtension(QStringLiteral("enterKeyIconSource"), m_iconSource);
    emit iconSourceChanged();
    updateInputMethod();
}

void KeelEnterKeyAttached::setText(const QString &v)
{
    if (v == m_text)
        return;
    m_text = v;
    writeExtension(QStringLiteral("enterKeyText"), m_text);
    emit textChanged();
    updateInputMethod();
}

int KeelEnterKeyAttached::enterKeyType() const
{
    // The documented theme icons map onto Qt's enter key types.
    const QString icon = m_iconSource.toString();
    if (icon.endsWith(QLatin1String("icon-m-enter-next")))
        return Qt::EnterKeyNext;
    if (icon.endsWith(QLatin1String("icon-m-enter-close")))
        return Qt::EnterKeyDone;
    if (icon.endsWith(QLatin1String("icon-m-enter-accept")))
        return Qt::EnterKeyGo;
    return Qt::EnterKeyDefault;
}

// A context whose only import is Qt Quick, so that "EnterKey" names Qt
// Quick's attached type (a Silica import would make it Silica's).
static QQmlContext *qtQuickContext(QQmlEngine *engine)
{
    static QHash<QQmlEngine *, QPointer<QObject>> holders;
    QPointer<QObject> &holder = holders[engine];
    if (!holder) {
        QQmlComponent component(engine);
        component.setData("import QtQuick 2.6\nQtObject {}", QUrl(QStringLiteral("qrc:/keel/enterkey.qml")));
        if (component.isReady())
            holder = component.create();
        if (holder)
            holder->setParent(engine);
    }
    return holder ? qmlContext(holder) : nullptr;
}

void KeelEnterKeyAttached::updateInputMethod()
{
    auto *item = qobject_cast<QQuickItem *>(parent());
    if (!item)
        return;
    // Qt Quick's EnterKey.type on the editor of a Silica text field.
    auto *editor = item->property("_editor").value<QQuickItem *>();
    QQmlEngine *engine = qmlEngine(item);
    if (QQmlContext *context = engine ? qtQuickContext(engine) : nullptr; editor && context) {
        QQmlProperty type(editor, QStringLiteral("EnterKey.type"), context);
        if (type.isValid())
            type.write(enterKeyType());
    }
    // Ask the input method to re-query the focused item.
    if (item->hasActiveFocus())
        QGuiApplication::inputMethod()->update(Qt::ImEnterKeyType);
}

KeelEnterKeyAttached *KeelEnterKey::qmlAttachedProperties(QObject *object)
{
    return new KeelEnterKeyAttached(object);
}

KeelEnterKeyAttached *KeelEnterKeyHelper::attachedTo(QObject *item) const
{
    if (!item)
        return nullptr;
    return qobject_cast<KeelEnterKeyAttached *>(qmlAttachedPropertiesObject<KeelEnterKey>(item, true));
}
